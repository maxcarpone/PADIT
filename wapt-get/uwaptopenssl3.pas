unit uwaptopenssl3;
{$mode objfpc}{$H+}

interface

uses Classes, SysUtils, IdSSL, IdGlobal;

type
  EWaptTLS = class(Exception);
  TWaptPasswordEvent = procedure(var Password: string) of object;

  TWaptTLSHandler = class(TIdSSLIOHandlerSocketBase)
  private
    FSession: Pointer;
    FVerifyPeer: Boolean;
    CA, CertFile, KeyFile: string;
    PasswordEvent: TWaptPasswordEvent;
    FAuthority: string;
    procedure Handshake;
    function Exchange(Op: Integer; Buf: Pointer; Count, Limit: Integer): Integer;
    procedure ReleaseSession;
    procedure Fail(const Operation: string; Code: Integer = 0);
  protected
    procedure SetURIToCheck(const AValue: string); override;
    procedure ConnectClient; override;
    procedure SetPassThrough(const AValue: Boolean); override;
    function RecvEnc(var ABuffer: TIdBytes): Integer; override;
    function SendEnc(const ABuffer: TIdBytes; const AOffset, ALength: Integer): Integer; override;
  public
    SendTimeout: Integer;
    procedure Configure(VerifyPeer: Boolean; const Trust, Cert, Key: string; Event: TWaptPasswordEvent);
    procedure WriteLn(const AOut: string; AByteEncoding: IIdTextEncoding = nil;
      ASrcEncoding: IIdTextEncoding = nil); overload; override;
    procedure ReadStream(AStream: TStream; AByteCount: TIdStreamSize = -1;
      AReadUntilDisconnect: Boolean = False); override;
    function Clone: TIdSSLIOHandlerSocketBase; override;
    procedure StartSSL; override;
    procedure Close; override;
    function Readable(AMSec: Integer = IdTimeoutDefault): Boolean; override;
    destructor Destroy; override;
  end;

implementation

uses Windows, WinSock2, IdURI, IdException, IdExceptionCore;

const
  HandshakeOp = 0;
  ReadOp = 1;
  WriteOp = 2;
  WantRead = 2;
  WantWrite = 3;
  ZeroReturn = 6;

var
  Lock: TRTLCriticalSection;
  Ready: Boolean;
  Crypto, TLS: HMODULE;
  ERR_clear_error: procedure; cdecl;
  ERR_get_error: function:Cardinal; cdecl;
  ERR_error_string_n: procedure(e:Cardinal; buf:PAnsiChar; n:SizeUInt); cdecl;
  OpenSSL_version_num: function:Cardinal; cdecl;
  X509_VERIFY_PARAM_set1_ip_asc: function(p:Pointer; ip:PAnsiChar):Integer; cdecl;
  TLS_client_method: function:Pointer; cdecl;
  SSL_CTX_new: function(m:Pointer):Pointer; cdecl;
  SSL_CTX_free: procedure(c:Pointer); cdecl;
  SSL_CTX_set_verify: procedure(c:Pointer; mode:Integer; cb:Pointer); cdecl;
  SSL_CTX_set_verify_depth: procedure(c:Pointer; depth:Integer); cdecl;
  SSL_CTX_load_verify_locations: function(c:Pointer; ca,dir:PAnsiChar):Integer; cdecl;
  SSL_CTX_set_default_passwd_cb: procedure(c,cb:Pointer); cdecl;
  SSL_CTX_set_default_passwd_cb_userdata: procedure(c,data:Pointer); cdecl;
  SSL_CTX_use_certificate_chain_file: function(c:Pointer; path:PAnsiChar):Integer; cdecl;
  SSL_CTX_use_PrivateKey_file: function(c:Pointer; path:PAnsiChar; fmt:Integer):Integer; cdecl;
  SSL_CTX_check_private_key: function(c:Pointer):Integer; cdecl;
  SSL_new: function(c:Pointer):Pointer; cdecl;
  SSL_free: procedure(s:Pointer); cdecl;
  SSL_get0_param: function(s:Pointer):Pointer; cdecl;
  SSL_set_hostflags: procedure(s:Pointer; flags:Cardinal); cdecl;
  SSL_set1_host: function(s:Pointer; host:PAnsiChar):Integer; cdecl;
  SSL_ctrl: function(s:Pointer; cmd,arg:Integer; data:Pointer):Integer; cdecl;
  SSL_set_fd: function(s:Pointer; fd:Integer):Integer; cdecl;
  SSL_connect: function(s:Pointer):Integer; cdecl;
  SSL_shutdown: function(s:Pointer):Integer; cdecl;
  SSL_get_error: function(s:Pointer; rc:Integer):Integer; cdecl;
  SSL_get_verify_result: function(s:Pointer):Integer; cdecl;
  SSL_pending: function(s:Pointer):Integer; cdecl;
  SSL_read: function(s,buf:Pointer; n:Integer):Integer; cdecl;
  SSL_write: function(s,buf:Pointer; n:Integer):Integer; cdecl;

function LocalDLL(const Name: string): HMODULE;
var
  Path: UnicodeString;
  Actual: array[0..32767] of WideChar;
begin
  Path := ExtractFilePath(UnicodeString(ParamStr(0))) + UnicodeString(Name);
  // LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32
  Result := LoadLibraryExW(PWideChar(Path), 0, $900);
  if Result = 0 then RaiseLastOSError;
  if (GetModuleFileNameW(Result, Actual, Length(Actual)) = 0) or
     (UnicodeCompareText(Path, UnicodeString(PWideChar(@Actual[0]))) <> 0) then
  begin
    FreeLibrary(Result);
    raise EWaptTLS.Create('Unexpected DLL path for ' + Name);
  end;
end;

procedure LoadAPI;
  procedure Bind(Module: HMODULE; var Target; const Name: AnsiString);
  begin
    Pointer(Target) := GetProcAddress(Module, PAnsiChar(Name));
    if Pointer(Target) = nil then raise EWaptTLS.Create('Missing OpenSSL export ' + Name);
  end;
begin
  EnterCriticalSection(Lock);
  try
    if Ready then Exit;
    if Crypto = 0 then Crypto := LocalDLL('libcrypto-3.dll');
    if TLS = 0 then TLS := LocalDLL('libssl-3.dll');
    Bind(Crypto, ERR_clear_error, 'ERR_clear_error');
    Bind(Crypto, ERR_get_error, 'ERR_get_error');
    Bind(Crypto, ERR_error_string_n, 'ERR_error_string_n');
    Bind(Crypto, OpenSSL_version_num, 'OpenSSL_version_num');
    Bind(Crypto, X509_VERIFY_PARAM_set1_ip_asc, 'X509_VERIFY_PARAM_set1_ip_asc');
    Bind(TLS, TLS_client_method, 'TLS_client_method');
    Bind(TLS, SSL_CTX_new, 'SSL_CTX_new');
    Bind(TLS, SSL_CTX_free, 'SSL_CTX_free');
    Bind(TLS, SSL_CTX_set_verify, 'SSL_CTX_set_verify');
    Bind(TLS, SSL_CTX_set_verify_depth, 'SSL_CTX_set_verify_depth');
    Bind(TLS, SSL_CTX_load_verify_locations, 'SSL_CTX_load_verify_locations');
    Bind(TLS, SSL_CTX_set_default_passwd_cb, 'SSL_CTX_set_default_passwd_cb');
    Bind(TLS, SSL_CTX_set_default_passwd_cb_userdata, 'SSL_CTX_set_default_passwd_cb_userdata');
    Bind(TLS, SSL_CTX_use_certificate_chain_file, 'SSL_CTX_use_certificate_chain_file');
    Bind(TLS, SSL_CTX_use_PrivateKey_file, 'SSL_CTX_use_PrivateKey_file');
    Bind(TLS, SSL_CTX_check_private_key, 'SSL_CTX_check_private_key');
    Bind(TLS, SSL_new, 'SSL_new');
    Bind(TLS, SSL_free, 'SSL_free');
    Bind(TLS, SSL_get0_param, 'SSL_get0_param');
    Bind(TLS, SSL_set_hostflags, 'SSL_set_hostflags');
    Bind(TLS, SSL_set1_host, 'SSL_set1_host');
    Bind(TLS, SSL_ctrl, 'SSL_ctrl');
    Bind(TLS, SSL_set_fd, 'SSL_set_fd');
    Bind(TLS, SSL_connect, 'SSL_connect');
    Bind(TLS, SSL_shutdown, 'SSL_shutdown');
    Bind(TLS, SSL_get_error, 'SSL_get_error');
    Bind(TLS, SSL_get_verify_result, 'SSL_get_verify_result');
    Bind(TLS, SSL_pending, 'SSL_pending');
    Bind(TLS, SSL_read, 'SSL_read');
    Bind(TLS, SSL_write, 'SSL_write');
    if (OpenSSL_version_num() shr 28) <> 3 then raise EWaptTLS.Create('OpenSSL 3 required');
    Ready := True;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function ReadPassword(Buf: PAnsiChar; Size, Writing: Integer; Data: Pointer): Integer; cdecl;
var
  H: TWaptTLSHandler;
  P: string;
begin
  Result := 0;
  try
    P := '';
    H := TWaptTLSHandler(Data);
    if Assigned(H.PasswordEvent) then H.PasswordEvent(P);
    if (Length(P) > 0) and (Length(P) < Size) then
    begin
      Move(P[1], Buf^, Length(P));
      Result := Length(P);
    end;
  except
    Result := 0;
  end;
end;

procedure TWaptTLSHandler.Fail(const Operation: string; Code: Integer);
var
  Msg: array[0..255] of AnsiChar;
  Verify: Integer;
begin
  ERR_error_string_n(ERR_get_error(), Msg, SizeOf(Msg));
  Verify := -1;
  if FSession <> nil then Verify := SSL_get_verify_result(FSession);
  raise EWaptTLS.CreateFmt('TLS %s (SSL=%d, verify=%d): %s', [Operation, Code, Verify, string(Msg)]);
end;

procedure TWaptTLSHandler.Configure(VerifyPeer: Boolean; const Trust, Cert, Key: string; Event: TWaptPasswordEvent);
begin
  // Reopen even when a bundle or client key changed in place.
  if (FSession <> nil) or BindingAllocated then Close;
  InputBuffer.Clear;
  FVerifyPeer := VerifyPeer;
  CA := Trust;
  CertFile := Cert;
  KeyFile := Key;
  PasswordEvent := Event;
end;

procedure TWaptTLSHandler.SetURIToCheck(const AValue: string);
var
  Target: TIdURI;
  Authority: string;
begin
  Target := TIdURI.Create(AValue);
  try
    Authority := LowerCase(Target.Protocol + '://' + Target.Host) + ':' + Target.Port;
  finally
    Target.Free;
  end;
  if (FSession <> nil) and (FAuthority <> Authority) then Close;
  FAuthority := Authority;
  inherited SetURIToCheck(AValue);
end;

procedure TWaptTLSHandler.WriteLn(const AOut: string; AByteEncoding, ASrcEncoding: IIdTextEncoding);
const
  ProxyAuth = 'Proxy-Authorization:';
begin
  // Indy adds the proxy header again on requests inside a CONNECT tunnel.
  // CONNECT itself is sent in pass-through mode. Entity bodies use Write.
  if not PassThrough and SameText(Copy(AOut, 1, Length(ProxyAuth)), ProxyAuth) then Exit;
  inherited WriteLn(AOut, AByteEncoding, ASrcEncoding);
end;

procedure TWaptTLSHandler.ReadStream(AStream: TStream; AByteCount: TIdStreamSize;
  AReadUntilDisconnect: Boolean);
begin
  try
    inherited ReadStream(AStream, AByteCount, AReadUntilDisconnect);
  except
    on E: EIdConnClosedGracefully do
    begin
      // IdHTTP swallows this exception even for a fixed Content-Length.
      if AReadUntilDisconnect or (AByteCount <= 0) then raise;
      Close;
      raise EWaptTLS.Create('Incomplete HTTP response');
    end;
  end;
end;

function TWaptTLSHandler.Exchange(Op: Integer; Buf: Pointer; Count, Limit: Integer): Integer;
const
  Names: array[0..2] of string = ('connect','read','write');
var
  E, N: Integer;
  Deadline, Left: Int64;
  FD: TFDSet;
  TV: TTimeVal;
  TimeoutPtr: PTimeVal;
begin
  if FSession = nil then raise EWaptTLS.Create('No TLS session');
  if (Limit = IdTimeoutDefault) or (Limit = 0) then Limit := 60000;
  Deadline := Int64(SysUtils.GetTickCount64) + Limit;
  try
    repeat
      ERR_clear_error();
      case Op of
        HandshakeOp: Result := SSL_connect(FSession);
        ReadOp: Result := SSL_read(FSession, Buf, Count);
        else Result := SSL_write(FSession, Buf, Count);
      end;
      if Result > 0 then Exit;
      E := SSL_get_error(FSession, Result);
      if (Op = ReadOp) and (E = ZeroReturn) then Exit(0);
      if not (E in [WantRead, WantWrite]) then Fail(Names[Op], E);
      // Retry the same operation and buffer, including read-needs-write.
      FD := Default(TFDSet);
      FD_SET(Binding.Handle, FD);
      TimeoutPtr := nil;
      if Limit > 0 then
      begin
        Left := Deadline - Int64(SysUtils.GetTickCount64);
        if Left <= 0 then Break;
        TV.tv_sec := Left div 1000;
        TV.tv_usec := (Left mod 1000) * 1000;
        TimeoutPtr := @TV;
      end;
      if E = WantRead then N := WinSock2.select(0, @FD, nil, nil, TimeoutPtr)
      else N := WinSock2.select(0, nil, @FD, nil, TimeoutPtr);
      if N = 0 then Break;
      if N < 0 then raise EWaptTLS.CreateFmt('TLS select error %d', [WSAGetLastError]);
    until False;
    case Op of
      HandshakeOp: raise EIdConnectTimeout.Create('TLS handshake timeout');
      ReadOp: raise EIdReadTimeout.Create('TLS read timeout');
      else raise EWaptTLS.Create('TLS write timeout');
    end;
  except
    // No SSL_shutdown on a fatal error or unfinished operation.
    ReleaseSession;
    Close;
    raise;
  end;
end;

procedure TWaptTLSHandler.StartSSL;
begin
  if PassThrough or (FSession <> nil) then Exit;
  try
    Handshake;
  except
    ReleaseSession;
    Close;
    raise;
  end;
end;

procedure TWaptTLSHandler.Handshake;
var
  Ctx: Pointer;
  Peer: AnsiString;
  R, Timeout: Integer;
  NonBlocking: Cardinal;
  Target: TIdURI;
begin
  LoadAPI;
  Peer := Host;
  if URIToCheck <> '' then
  begin
    Target := TIdURI.Create(URIToCheck);
    try
      Peer := Target.Host;
    finally
      Target.Free;
    end;
  end;
  if Copy(Peer, 1, 1) = '[' then Peer := Copy(Peer, 2, Length(Peer)-2);
  if (Peer = '') or (Pos(#0, Peer) > 0) then raise EWaptTLS.Create('Invalid TLS host');
  Timeout := ConnectTimeout;
  if Timeout <= 0 then Timeout := ReadTimeout;
  if Timeout <= 0 then Timeout := 60000;
  NonBlocking := 1;
  if ioctlsocket(Binding.Handle, LongInt(FIONBIO), NonBlocking) <> 0 then
    raise EWaptTLS.CreateFmt('TLS nonblocking error %d', [WSAGetLastError]);
  ERR_clear_error();
  Ctx := SSL_CTX_new(TLS_client_method());
  if Ctx = nil then Fail('context');
  try
    // Only the explicit legacy mode skips peer verification.
    // It encrypts traffic but cannot prevent server impersonation.
    if FVerifyPeer then
    begin
      if CA = '' then raise EWaptTLS.Create('TLS peer verification requires a CA path');
      SSL_CTX_set_verify(Ctx, 1, nil); // SSL_VERIFY_PEER
      SSL_CTX_set_verify_depth(Ctx, 20);
      if DirectoryExists(CA) then
        R := SSL_CTX_load_verify_locations(Ctx, nil, PAnsiChar(CA))
      else
        R := SSL_CTX_load_verify_locations(Ctx, PAnsiChar(CA), nil);
      if R <> 1 then Fail('CA');
    end;
    if (CertFile <> '') and (KeyFile <> '') then
    begin
      SSL_CTX_set_default_passwd_cb(Ctx, @ReadPassword);
      SSL_CTX_set_default_passwd_cb_userdata(Ctx, Self);
      if SSL_CTX_use_certificate_chain_file(Ctx, PAnsiChar(CertFile)) <> 1 then Fail('client certificate');
      if SSL_CTX_use_PrivateKey_file(Ctx, PAnsiChar(KeyFile), 1) <> 1 then Fail('client key');
      if SSL_CTX_check_private_key(Ctx) <> 1 then Fail('key mismatch');
    end;
    FSession := SSL_new(Ctx);
    if FSession = nil then Fail('session');
    try
      if X509_VERIFY_PARAM_set1_ip_asc(SSL_get0_param(FSession), PAnsiChar(Peer)) <> 1 then
      begin
        if FVerifyPeer then
        begin
          SSL_set_hostflags(FSession, 4); // X509_CHECK_FLAG_NO_PARTIAL_WILDCARDS
          if SSL_set1_host(FSession, PAnsiChar(Peer)) <> 1 then Fail('hostname');
        end;
        if SSL_ctrl(FSession, 55, 0, PAnsiChar(Peer)) <> 1 then Fail('SNI');
      end;
      if SSL_set_fd(FSession, Integer(Binding.Handle)) <> 1 then Fail('socket');
      Exchange(HandshakeOp, nil, 0, Timeout);
    except
      ReleaseSession;
      raise;
    end;
  finally
    SSL_CTX_free(Ctx);
  end;
end;

procedure TWaptTLSHandler.ConnectClient;
var
  Plain: Boolean;
begin
  ReleaseSession;
  Plain := fPassThrough;
  fPassThrough := True;
  try
    inherited ConnectClient;
  finally
    fPassThrough := Plain;
  end;
  StartSSL;
end;

procedure TWaptTLSHandler.SetPassThrough(const AValue: Boolean);
begin
  if AValue and (FSession <> nil) then Close;
  inherited SetPassThrough(AValue);
  if not AValue and BindingAllocated then StartSSL; // after HTTP CONNECT
end;

function TWaptTLSHandler.RecvEnc(var ABuffer: TIdBytes): Integer;
begin
  if Length(ABuffer) = 0 then Exit(0);
  Result := Exchange(ReadOp, @ABuffer[0], Length(ABuffer), ReadTimeout);
end;

function TWaptTLSHandler.SendEnc(const ABuffer: TIdBytes; const AOffset, ALength: Integer): Integer;
begin
  if (AOffset < 0) or (ALength < 0) or (AOffset > Length(ABuffer)) or
     (ALength > Length(ABuffer) - AOffset) then
    raise ERangeError.Create('Invalid TLS write range');
  if ALength = 0 then Exit(0);
  Result := Exchange(WriteOp, @ABuffer[AOffset], ALength, SendTimeout);
end;

function TWaptTLSHandler.Readable(AMSec: Integer): Boolean;
begin
  Result := ((FSession <> nil) and (SSL_pending(FSession) > 0)) or inherited Readable(AMSec);
end;

function TWaptTLSHandler.Clone: TIdSSLIOHandlerSocketBase;
var
  H: TWaptTLSHandler;
begin
  H := TWaptTLSHandler.Create(nil);
  H.SendTimeout := SendTimeout;
  H.FVerifyPeer := FVerifyPeer;
  H.CA := CA;
  H.CertFile := CertFile;
  H.KeyFile := KeyFile;
  H.PasswordEvent := PasswordEvent;
  Result := H;
end;

procedure TWaptTLSHandler.ReleaseSession;
begin
  if FSession <> nil then SSL_free(FSession);
  FSession := nil;
end;

procedure TWaptTLSHandler.Close;
begin
  if (FSession <> nil) and BindingAllocated then SSL_shutdown(FSession);
  ReleaseSession;
  inherited Close;
end;

destructor TWaptTLSHandler.Destroy;
begin
  ReleaseSession;
  inherited Destroy;
end;

initialization
  InitCriticalSection(Lock);
finalization
  DoneCriticalSection(Lock);
end.
