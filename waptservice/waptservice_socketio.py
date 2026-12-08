# -*- coding: utf-8 -*-
# -----------------------------------------------------------------------
#    This file is part of WAPT
#    Copyright (C) 2013  Tranquil IT Systems http://www.tranquil.it
#    WAPT aims to help Windows systems administrators to deploy
#    setup and update applications on users PC.
#
#    WAPT is free software: you can redistribute it and/or modify
#    it under the terms of the GNU General Public License as published by
#    the Free Software Foundation, either version 3 of the License, or
#    (at your option) any later version.
#
#    WAPT is distributed in the hope that it will be useful,
#    but WITHOUT ANY WARRANTY; without even the implied warranty of
#    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#    GNU General Public License for more details.
#
#    You should have received a copy of the GNU General Public License
#    along with WAPT.  If not, see <http://www.gnu.org/licenses/>.
#
# -----------------------------------------------------------------------
from __future__ import absolute_import
import time
import sys
import os
import datetime
import logging
import threading
import platform
import re

try:
    wapt_root_dir = os.path.abspath(os.path.join(os.path.dirname(__file__),'..'))
except:
    wapt_root_dir = 'c:/tranquilit/wapt'

from waptutils import __version__

from socketIO_client import SocketIO, LoggingSocketIONamespace,SocketIONamespace

import logging
import sqlite3

import json
import StringIO

import thread
import threading

import Queue
import traceback
import locale

import datetime
import copy

import tempfile

import setuphelpers

# wapt specific stuff
from waptutils import ensure_unicode,ensure_list,jsondump, is_between_two_times

from waptpackage import PackageEntry,WaptLocalRepo,WaptPackage,EWaptException
from waptcrypto import SSLVerifyException,SSLCABundle,SSLCertificate,SSLPrivateKey

from common import Wapt

from waptservice.waptservice_common import waptservice_remote_actions,waptconfig,WaptServiceConfig
from waptservice.waptservice_common import WaptUpdate,WaptUpgrade,WaptUpdateServerStatus,WaptRegisterComputer
from waptservice.waptservice_common import WaptCleanup,WaptPackageInstall,WaptPackageRemove,WaptPackageForget,WaptLongTask,WaptAuditPackage

try:
    from waptenterprise.waptservice.repositories import WaptSyncRepo
except:
    WaptSyncRepo = None

try:
    from waptenterprise.waptservice.enterprise import WaptRunSessionSetup
except:
    WaptRunSessionSetup = None

from waptservice.plugins import *

logger = logging.getLogger('waptws')

# Websocket stuff
##### API V2 #####
def make_response(result = {},success=True,error_code='',msg='',uuid=None,request_time=None):
    data = dict(
            uuid = uuid,
            success = success,
            msg = msg,
            error_code = error_code,
            result = result,
            request_time = request_time,
            )
    return data

def make_response_from_exception(exception,error_code='',uuid=None,request_time=None):
    """Create a standard answer for websocket callback exception

    Returns:
        dict: {success : False, msg : message from exception, error_code : classname of exception if not provided}
   """
    if not error_code:
        error_code = type(exception).__name__.lower()

    data = dict(
            uuid = uuid,
            success = False,
            msg = "Error on client: %s" % repr(exception),
            error_code = error_code,
            request_time = request_time,
            )
    return data

def wait_for_event_send_tasks(task_manager,last_received_event_id,timeout,uuid,result_callback):
    data = None
    start_time = time.time()
    while True:
        actual_last_event_id = task_manager.events.last_event_id()
        if actual_last_event_id is not None and actual_last_event_id <= last_received_event_id:
            data = {'last_event_id':task_manager.events.last_event_id()}
            if time.time() - start_time > timeout:
                break
        elif actual_last_event_id is None or actual_last_event_id > last_received_event_id:
            data = task_manager.tasks_status()
            break

        if time.time() - start_time > timeout:
            break

        # avoid eating cpu
        time.sleep(0.1)

    result_callback(make_response(data,uuid=uuid,))


class ThreadPool(object):
    """Pool of threads consuming tasks from a queue"""
    def __init__(self, num_threads):
        self.tasks = Queue.Queue(num_threads)
        for _ in range(num_threads):
            Worker(self.tasks)

    def add_task(self, func, *args, **kargs):
        """Add a task to the queue"""
        self.tasks.put((func, args, kargs))

    def wait_completion(self):
        """Wait for completion of all the tasks in the queue"""
        self.tasks.join()

class Worker(threading.Thread):
    """Thread executing tasks from a given tasks queue"""
    def __init__(self, tasks):
        threading.Thread.__init__(self)
        self.tasks = tasks
        self.daemon = True
        self.start()

    def run(self):
        while True:
            func, args, kargs = self.tasks.get()
            try:
                func(*args, **kargs)
            except Exception as e:
                logger.info(u"%s" % ensure_unicode(e))
            finally:
                self.tasks.task_done()


class WaptSocketIORemoteCalls(SocketIONamespace):

    def initialize(self):
        """Initialize custom variables here.
        You can override this method."""
        logger.debug('New waptremotecall instance created...')
        self.task_manager = None
        self.wapt = None
        self.config = None
        self.pool = None

    def on_trigger_host_action(self,args,result_callback=None):
        try:
            start_time = time.time()
            actions = args
            if not isinstance(actions,list):
                actions =[actions]
            # check signatures
            if not self.wapt:
                raise Exception('Wapt not available')
            verified_by = None
            for action in actions:
                logger.info('Host actions "%s" triggered by SocketIO by %s' % (action['action'],action['signer']))
                name = action['action']
                verified_by = None
                # full cert chain provided with the signed action
                if action.get('signer_certificate',None):
                    signer_cert_ca = SSLCABundle()
                    signer_cert_ca.add_certificates_from_pem(action['signer_certificate'])
                    signer_cert_chain = signer_cert_ca.certificates()
                else:
                    # only sha256 fingerprint provided. (lighter). issuer must be in the authorized cabundle
                    signer_cert = self.wapt.cabundle.certificate(action['signer'])
                    if signer_cert:
                        signer_cert_chain = [signer_cert]
                    else:
                        signer_cert_chain = []
                chain = self.wapt.cabundle.check_certificates_chain(signer_cert_chain)
                if chain:
                    required_attributes = ['uuid','action']
                    if name in ['trigger_install_packages','trigger_remove_packages','trigger_forget_packages']:
                        required_attributes.append('packages')
                    if name in ['trigger_change_description']:
                        required_attributes.append('computer_description')
                    if name in waptservice_remote_actions:
                        required_attributes.extend(waptservice_remote_actions[name].required_attributes)

                    verified_by = chain[0].verify_claim(action,max_age_secs=waptconfig.signature_clockskew,
                        required_attributes=required_attributes)
                else:
                    raise SSLVerifyException('Untrusted certificate %s for signed action %s, aborting' % (signer_cert_chain,action))

                if not verified_by:
                    raise SSLVerifyException('Bad signature for action %s, aborting' % action)

            if verified_by:
                verified_by = verified_by.get('verified_by',None)

            result = []
            for action in actions:
                uuid = action['uuid']
                if uuid != self.wapt.host_uuid:
                    raise Exception('Task is not targeted to this host. task''s uuid does not match host''uuid')
                name = action['action']
                if name in ['trigger_cancel_all_tasks']:
                    data = [t.as_dict() for t in self.task_manager.cancel_all_tasks()]
                    result.append(data)

                elif name in ['trigger_host_update','trigger_host_register']:
                    if name == 'trigger_host_update':
                        task = WaptUpdate()
                    elif name == 'trigger_host_register':
                        task = WaptRegisterComputer(computer_description = action.get('computer_description',None))
                    task.force = action.get('force',False)
                    task.notify_user = action.get('notify_user',False)
                    task.notify_server_on_finish = action.get('notify_server',False)
                    task.created_by = verified_by
                    data = self.task_manager.add_task(task).as_dict()
                    result.append(data)

                elif name in ['trigger_change_description']:
                    desc = action.get('computer_description',None)
                    if desc is not None:
                        setuphelpers.set_computer_description(desc)
                        msg = u'Computer description of %s changed to %s' % (setuphelpers.get_hostname(),setuphelpers.get_computer_description())
                        if not setuphelpers.get_computer_description() == desc:
                            raise Exception(u'Computer description has not been changed')
                        result.append(dict(success=True,
                            msg = msg,
                            result = msg,
                            ))
                        if action.get('notify_server',False):
                            task = WaptUpdate(created_by=verified_by)
                            task.notify_server_on_finish = True
                            self.task_manager.add_task(task)
                            result.append(task.as_dict())

                elif name == 'trigger_host_upgrade':
                    notify_user = action.get('notify_user',False)
                    notify_server_on_finish = action.get('notify_server',False)
                    force = action.get('force',False)
                    only_priorities = action.get('only_priorities',None)
                    only_if_not_process_running = action.get('only_if_not_process_running',False)
                    update_packages = action.get('update',True)

                    if update_packages:
                        result.append(self.task_manager.add_task(WaptUpdate(force=force,notify_user=notify_user,
                            )).as_dict())

                    result.append(self.task_manager.add_task(WaptUpgrade(notify_user=notify_user,
                            created_by=verified_by,
                            only_priorities=only_priorities,
                            only_if_not_process_running=only_if_not_process_running,
                            force=force
                            )).as_dict())


                    result.append(self.task_manager.add_task(WaptCleanup(notify_user=False,created_by=verified_by,priority=200)).as_dict())
                    if WaptRunSessionSetup:
                        result.append(self.task_manager.add_task(WaptRunSessionSetup()).as_dict())

                elif name in  ['trigger_install_packages','trigger_remove_packages','trigger_forget_packages']:
                    packagenames = action['packages']
                    only_priorities = action.get('only_priorities',None)
                    only_if_not_process_running = action.get('only_if_not_process_running',False)

                    for packagename in packagenames:
                        if name == 'trigger_install_packages':
                            task = WaptPackageInstall(packagenames=packagename)
                        elif name == 'trigger_remove_packages':
                            task = WaptPackageRemove(packagenames=packagename)
                        elif name == 'trigger_forget_packages':
                            task = WaptPackageForget(packagenames=packagename)
                        task.force = action.get('force',False)
                        task.notify_user = action.get('notify_user',False)
                        task.notify_server_on_finish = action.get('notify_server',False)
                        task.created_by=verified_by
                        task.only_priorities=only_priorities
                        task.only_if_not_process_running=only_if_not_process_running


                        result.append(self.task_manager.add_task(task).as_dict())

                    if name == 'trigger_install_packages':
                        self.task_manager.add_task(WaptAuditPackage(packagenames=packagenames,
                                force=task.force,
                                notify_user=task.notify_user,
                                notify_server_on_finish=task.notify_server_on_finish,
                                priority=200)).as_dict()

                    if WaptRunSessionSetup:
                        self.task_manager.add_task(WaptRunSessionSetup())

                elif name == 'trigger_waptservicerestart':
                    try:
                        if platform.system() == 'Windows':
                            try:
                                msg = setuphelpers.create_onetime_task('waptservicerestart','cmd.exe','/C net stop waptservice & net start waptservice')
                            except:
                                time.sleep(2)
                                # restart by nssm
                                os._exit(10)
                        elif platform.system() == 'Darwin':
                            msg = setuphelpers.run('launchctl unload /Library/LaunchDaemons/com.tranquilit.tis-waptagent.plist;launchctl trigload /Library/LaunchDaemons/com.tranquilit.tis-waptagent.plist;')
                        else:
                            msg = setuphelpers.run('systemctl restart waptservice')
                        result.append(dict(success=True,msg = msg,result = msg))
                    except:
                        # restart by nssm
                        os._exit(10)
                elif name == 'trigger_longtask':
                    task = WaptLongTask()
                    task.force = args.get('force',False)
                    task.notify_user = args.get('notify_user',False)
                    task.notify_server_on_finish = args.get('notify_server',False)
                    task.created_by=verified_by
                    result.append(self.task_manager.add_task(task).as_dict())
                elif name in waptservice_remote_actions:
                    waptservice_remote_actions[name].trigger_action(self,action,verified_by)
                else:
                    raise EWaptException('Unhandled remote action %s' % name)

            #self.emit('trigger_update_result',{'result':data})
            if result_callback:
                result_callback(make_response(result,uuid=self.wapt.host_uuid,request_time=time.time()-start_time))
        except BaseException as e:
            logger.info('Exception for actions %s: %s' % (repr(args),repr(e)))
            if result_callback:
                result_callback(make_response_from_exception(e,uuid=self.wapt.host_uuid,request_time=time.time()-start_time))

    def on_get_tasks_status(self,args,result_callback=None):
        # check signatures
        try:
            if not self.wapt:
                raise Exception('Wapt not available')

            uuid = args.get('uuid','')
            if uuid != self.wapt.host_uuid:
                raise Exception(u'Task is not targeted to this host. task''s uuid does not match host''uuid')

            timeout = float(args.get('timeout','10.0'))
            last_received_event_id = int(args.get('last_event_id','-1'))

            data = None
            # wait for tasks and send them using websockets in a separate Thread
            if self.task_manager.events and result_callback:
                self.pool.add_task(wait_for_event_send_tasks,self.task_manager,last_received_event_id,timeout,self.wapt.host_uuid,result_callback)
            else:
                data = self.task_manager.tasks_status()
                time.sleep(0.1)
            if data and result_callback:
                result_callback(make_response(data,uuid=self.wapt.host_uuid,))

        except BaseException as e:
            logger.info(u'Exception for actions %s: %s' % (repr(args),repr(e)))
            if result_callback:
                result_callback(make_response_from_exception(e,uuid=self.wapt.host_uuid))

    def on_wapt_ping(self,args):
        logger.debug('wapt_ping... %s'% (args,))
        self.emit('wapt_pong')

    def on_sync_remote_repo(self,args):
        logger.debug('Synchronize local remote repo %s' % (args,))
        if waptconfig.enable_remote_repo and WaptSyncRepo is not None:
            if not(waptconfig.local_repo_time_for_sync_start) or is_between_two_times(waptconfig.local_repo_time_for_sync_start,waptconfig.local_repo_time_for_sync_end):
                try:
                    self.task_manager.add_task(WaptSyncRepo(notifyuser=False,created_by='SERVER',socketio_client=self))
                except Exception as e:
                    logger.debug(u'Error syncing local repo with server repo : %s' % e)
            else:
                self.emit("synchronization_not_in_time_range")
        else:
            self.emit("synchronization_not_a_local_remote_repo")

    def on_sync_remote_repo_force(self,args):
        logger.debug('Synchronize local remote repo %s' % (args,))
        if waptconfig.enable_remote_repo and WaptSyncRepo is not None:
            try:
                self.task_manager.add_task(WaptSyncRepo(notifyuser=False,created_by='SERVER',socketio_client=self))
            except Exception as e:
                logger.debug(u'Error syncing local repo with server repo : %s' % e)
        else:
            self.emit("synchronization_not_a_local_remote_repo")

    def on_audit_remote_repo(self,args):
        logger.debug('Auditing files of remote repo %s' % (args,))
        if waptconfig.enable_remote_repo and WaptSyncRepo is not None:
            try:
                self.task_manager.add_task(WaptSyncRepo(notifyuser=False,created_by='SERVER',audit=True,socketio_client=self))
            except Exception as e:
                logger.debug(u'Error auditing local repo with server repo : %s' % e)
        else:
            self.emit("synchronization_not_a_local_remote_repo")

    def on_error(self, data):
        raise _SocketIORetry('Socket.IO namespace refused')

    def on_close(self):
        raise _SocketIORetry('Engine.IO session closed')

    def on_wapt_force_reconnect(self,args=None):
        logger.info('Socket.IO reconnect requested by server')
        self.disconnect()

    def on_message(self,message):
        logger.debug(u'socket.io message : %s' % message)

    def on_wapt_trigger_update_status(self,message):
        logger.info(u'trigger update status from server: %s' % message)
        task = WaptUpdate()
        task.force = False
        task.notify_user = False
        task.notify_server_on_finish = True
        task.created_by = 'waptservice'
        self.task_manager.add_task(task).as_dict()

    def on_event(self,event,*args):
        logger.debug(u'socket.io event : %s, args: %s' % (event,args))


class _SocketIORetry(Exception):
    pass


class _SocketIOLogFilter(logging.Filter):
    """urllib3 logs the request URL, including its authentication query."""
    def filter(self, record):
        message = record.getMessage()
        redacted = re.sub(r'([?&]token=)[^&\s\'"]+', r'\1[redacted]', message)
        if redacted != message:
            record.msg, record.args = redacted, ()
        return True


class _WaptSocketIO(SocketIO):
    """One Engine.IO session per token, with retries owned by the service."""
    heartbeat_join_timeout = 1.0

    def __init__(self, **kwargs):
        self._session_started = False
        self._session_closed = False
        self._heartbeat_lock = threading.Lock()
        self._heartbeat_sending = False
        self._heartbeat_cleanup = False
        try:
            super(_WaptSocketIO, self).__init__(**kwargs)
        except Exception:
            self._close()
            raise

    def _get_engineIO_session(self):
        if self._session_started or self._session_closed:
            raise _SocketIORetry('Engine.IO session ended')
        self._session_started = True
        return super(_WaptSocketIO, self)._get_engineIO_session()

    def _log(self, level, msg, *attrs):
        # The library logs entire packets and transport exceptions with URLs.
        # The service reports connection stages without these payloads.
        pass

    def _ping(self, engineIO_packet_data=''):
        with self._heartbeat_lock:
            if self._session_closed:
                return
            self._heartbeat_sending = True
        try:
            super(_WaptSocketIO, self)._ping(engineIO_packet_data)
        except _SocketIORetry:
            # The reader owns the retry; the heartbeat may race with teardown.
            return
        finally:
            with self._heartbeat_lock:
                self._heartbeat_sending = False
                cleanup = self._heartbeat_cleanup
            if cleanup:
                self._close_transport()

    def _close_transport(self):
        transport = getattr(self, '_transport_instance', None)
        session = getattr(self, '_http_session', None)
        try:
            websocket = getattr(transport, '_connection', None)
            if websocket is not None:
                websocket.close()
        finally:
            if session is not None:
                session.params.pop('token', None)
                session.close()

    def _close(self):
        if self._session_closed:
            return
        self._session_closed = True
        self._wants_to_close = True
        opened = getattr(self, '_opened', False)
        self._opened = False
        heartbeat = getattr(self, '_heartbeat_thread', None)
        transport = getattr(self, '_transport_instance', None)
        if heartbeat is not None:
            heartbeat.halt()
            heartbeat.join(self.heartbeat_join_timeout)
            if heartbeat.is_alive():
                # A pending POST may hold the transport's send lock. Leave the
                # old transport to that heartbeat until its request returns.
                with self._heartbeat_lock:
                    if self._heartbeat_sending:
                        self._heartbeat_cleanup = True
                        return
                self._close_transport()
                return
        try:
            if opened and transport is not None:
                transport.send_packet(1)
        except Exception:
            logger.debug('Socket.IO transport closed without acknowledgement')
        finally:
            self._close_transport()

    def _on_disconnect(self, packet):
        super(_WaptSocketIO, self)._on_disconnect(packet)
        raise _SocketIORetry('Socket.IO namespace disconnected')

    def _on_event(self, packet):
        if not getattr(packet.namespace, '_connected', False):
            raise _SocketIORetry('Socket.IO namespace not authenticated')
        return super(_WaptSocketIO, self)._on_event(packet)


class WaptSocketIOClient(threading.Thread):
    def __init__(self,config_filename = 'c:/wapt/wapt-get.ini',task_manager=None,request_timeout=None):
        threading.Thread.__init__(self)
        self.name = 'SocketIOClient'
        self.config_filename = config_filename
        self.task_manager = task_manager
        self.config = WaptServiceConfig(config_filename)
        self.socketio_client = None
        self.wapt_remote_calls = None
        self.remote_call_pool = ThreadPool(5)
        if request_timeout is None:
            request_timeout = self.config.websockets_request_timeout
        self.request_timeout = request_timeout

    def _connect(self, wapt):
        token = wapt.get_auth_token('websocket')
        if not token:
            raise _SocketIORetry('Socket.IO token unavailable')
        kwargs = dict(
            params={'uuid': wapt.host_uuid, 'token': token},
            cert=(wapt.get_host_certificate_filename(), wapt.get_host_key_filename()))
        proxies = self.config.waptserver.proxies
        if proxies and proxies.get(self.config.websockets_proto) is not None:
            kwargs['proxies'] = proxies

        return _WaptSocketIO(
            host="%s://%s" % (self.config.websockets_proto, self.config.websockets_host),
            port=self.config.websockets_port,
            Namespace=WaptSocketIORemoteCalls,
            resource=self.config.websockets_root,
            verify=self.config.websockets_verify_cert,
            wait_for_connection=False,
            transport=['websocket'],
            ping_interval=self.config.websockets_ping,
            hurry_interval_in_seconds=self.config.websockets_hurry_interval,
            request_timeout=self.request_timeout,
            **kwargs)

    def run(self):
        pool_logger = logging.getLogger('urllib3.connectionpool')
        log_filter = _SocketIOLogFilter()
        pool_logger.addFilter(log_filter)
        try:
            self.config.reload_if_updated()
            with Wapt(config_filename=self.config.config_filename) as wapt:
                self._run_connections(wapt)
        finally:
            pool_logger.removeFilter(log_filter)

    def _run_connections(self, wapt):
        while True:
            client = None
            try:
                if self.config.reload_if_updated():
                    wapt.reload_config_if_updated()
                if self.config.websockets_host:
                    client = self._connect(wapt)
                    namespace = client.get_namespace()
                    namespace.wapt = wapt
                    namespace.config = self.config
                    namespace.task_manager = self.task_manager
                    namespace.pool = self.remote_call_pool
                    interval = self.config.websockets_check_config_interval
                    client.wait(interval, for_connect=True)
                    if not client.connected or not getattr(namespace, '_connected', False):
                        raise _SocketIORetry('Socket.IO namespace not authenticated')

                    self.socketio_client = client
                    logger.info('Socket.IO namespace authenticated')
                    while not self.config.reload_if_updated():
                        client.emit('wapt_pong')
                        start = time.time()
                        client.wait(interval)
                        if (not client.connected or not getattr(namespace, '_connected', False) or
                                time.time() - start < interval - 2):
                            raise _SocketIORetry('Socket.IO session ended')
                    wapt.reload_config_if_updated()
            except Exception as error:
                # The underlying exception can contain the token or request URL.
                reason = error.args[0] if type(error) is _SocketIORetry else type(error).__name__
                logger.info('Socket.IO retry in %ss (%s)', self.config.websockets_retry_delay, reason)
            finally:
                self.socketio_client = None
                if client is not None:
                    try:
                        client.disconnect()
                    except Exception:
                        logger.debug('Socket.IO session cleanup reported an error')
            time.sleep(self.config.websockets_retry_delay)

if __name__ == "__main__":
    pass