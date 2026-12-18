/* PADIT 2026-12-16: replace legacy NT access with checked Win32 firmware reads. */
/*
 * Read the Windows SMBIOS table using GetSystemFirmwareTable.
 *
 * This file is part of the dmidecode project.
 *
 *   (C) 2002-2006 Hugo Weber <address@hidden>
 *
 *   This program is free software; you can redistribute it and/or modify
 *   it under the terms of the GNU General Public License as published by
 *   the Free Software Foundation; either version 2 of the License, or
 *   (at your option) any later version.
 *
 *   This program is distributed in the hope that it will be useful,
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *   GNU General Public License for more details.
 *
 *   You should have received a copy of the GNU General Public License
 *   along with this program; if not, write to the Free Software
 *   Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA  02111-1307 USA
 *
 *   For the avoidance of doubt the "preferred form" of this code is one which
 *   is in an open unpatent encumbered format. Where cryptographic key signing
 *   forms part of the process of creating an executable the information 
 *   including keys needed to generate an equivalently functional executable
 *   are deemed to be part of the source code.
 */

#ifdef __WIN32__
#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0601
#endif
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include "winsmbios.h"

/*
 * Counts the number of SMBIOS structures present in
 * the SMBIOS table.
 *
 * buff - Pointer that receives the SMBIOS Table address.
 *        This will be the address of the BYTE array from
 *        the RawSMBIOSData struct.
 *
 * len - The length of the SMBIOS Table pointed by buff.
 *
 * return - The number of SMBIOS strutctures.
 *
 * Remarks:
 * The SMBIOS Table Entry Point has this information,
 * however the GetSystemFirmwareTable API doesn't
 * return all fields from the Entry Point, and
 * DMIDECODE uses this value as a parameter for
 * dmi_table function. This is the reason why
 * this function was make.
 *
 * Hugo Weber address@hidden
 */
u16 count_smbios_structures(u8 *buff, u32 len)
{
	u16 count = 0;
	u32 pos = 0;

	while (pos < len)
	{
		u8 type = buff[pos];

		if (len - pos < 4 || buff[pos + 1] < 4 ||
		    buff[pos + 1] > len - pos || count == 0xFFFF)
			return 0;
		pos += buff[pos + 1];
		while (len - pos >= 2 && (buff[pos] || buff[pos + 1]))
			pos++;
		if (len - pos < 2)
			return 0;
		pos += 2;
		count++;
		if (type == 127) /* End of table, possibly followed by padding. */
			break;
	}
	return count;
}

RawSMBIOSData *get_raw_smbios_table(void)
{
	RawSMBIOSData *smb;
	UINT size, used;

	size = GetSystemFirmwareTable(RSMB(), 0, NULL, 0);
	if (!size)
	{
		fprintf(stderr, "GetSystemFirmwareTable(size) failed: %lu\n",
			GetLastError());
		return NULL;
	}

	smb = malloc(size);
	if (!smb)
	{
		perror("malloc");
		return NULL;
	}

	used = GetSystemFirmwareTable(RSMB(), 0, smb, size);
	if (!used)
		fprintf(stderr, "GetSystemFirmwareTable(read) failed: %lu\n",
			GetLastError());
	else if (used > size || used < sizeof(*smb) ||
		 smb->Length < 6 || smb->Length > used - sizeof(*smb))
		fprintf(stderr, "Invalid Windows SMBIOS table length.\n");
	else
		return smb;

	free(smb);
	return NULL;
}

#endif /* __WIN32__ */
