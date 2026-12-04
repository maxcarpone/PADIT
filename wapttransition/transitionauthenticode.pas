unit transitionauthenticode;

{$mode objfpc}{$H+}

interface

uses Windows, SysUtils;

procedure CheckIsolatedInstaller(Installer: THandle; const ApprovedDER: TBytes;
  const ExpectedFileSHA256, ExpectedSignerSHA256: string);

procedure CheckIsolatedInstallerFromHandles(Image, Certificate: THandle;
  const ExpectedFileSHA256, ExpectedSignerSHA256: string);

procedure CheckIsolatedInstallerFiles(const ImagePath, CertificatePath: UnicodeString;
  const ExpectedFileSHA256, ExpectedSignerSHA256: string);

procedure CheckPinnedEngine(Image: THandle; const ExpectedSignerSHA256: string);

implementation

uses JwaWinCrypt, JwaImageHlp, transitionsecurity, transitionstorage;

const
  Encoding = X509_ASN_ENCODING or PKCS_7_ASN_ENCODING;
  IndirectOID = '1.3.6.1.4.1.311.2.1.4';
  PEImageOID = '1.3.6.1.4.1.311.2.1.15';
  SHA256OID = '2.16.840.1.101.3.4.2.1';
  CodeSigningOID = '1.3.6.1.5.5.7.3.3';
  PETypedSubject: TGUID = '{C689AAB8-8E78-11D0-8C47-00C04FC295EE}';
  MaxSignature = 1024 * 1024;
  Sha256Algorithm = $0000800C;
  AllPECertificateTypes = $00FF;
  PKCSSignedDataCertificate = 2;

type
  // mssip.h, Win32 layout. Keep fields even when the PE provider does not use them.
  TSIPSubjectInfo = record
    Size: DWORD;
    SubjectType: PGUID;
    FileHandle: THandle;
    FileName, DisplayName: PWideChar;
    Reserved1, InternalVersion: DWORD;
    Provider: HCRYPTPROV;
    DigestAlgorithm: CRYPT_ALGORITHM_IDENTIFIER;
    Flags, EncodingType, Reserved2, CAPISettings, SecuritySettings, Index, UnionChoice: DWORD;
    AdditionalInfo, ClientData: Pointer;
  end;

  PSIPIndirectData = ^TSIPIndirectData;
  TSIPIndirectData = record
    Data: CRYPT_ATTRIBUTE_TYPE_VALUE;
    DigestAlgorithm: CRYPT_ALGORITHM_IDENTIFIER;
    Digest: CRYPT_HASH_BLOB;
  end;

  TPECertificateHeader = packed record
    Length: DWORD;
    Revision, Kind: Word;
  end;

function SIPSubject(FileName: PWideChar; FileHandle: THandle; out Subject: TGUID): BOOL;
  stdcall; external 'crypt32.dll' name 'CryptSIPRetrieveSubjectGuid';
function SIPVerify(var Subject: TSIPSubjectInfo; Data: PSIPIndirectData): BOOL;
  stdcall; external 'crypt32.dll' name 'CryptSIPVerifyIndirectData';

procedure Require(Condition: Boolean; const Reason: string);
begin
  if not Condition then raise Exception.Create(Reason);
end;

function MessageData(Msg: HCRYPTMSG; Param: DWORD): TBytes;
var
  Size: DWORD;
begin
  Result := nil;
  Size := 0;
  Require(CryptMsgGetParam(Msg, Param, 0, nil, Size) and
    (Size > 0) and (Size <= MaxSignature), 'Invalid Authenticode CMS parameter');
  SetLength(Result, Size);
  Require(CryptMsgGetParam(Msg, Param, 0, @Result[0], Size) and
    (Size = DWORD(Length(Result))), 'Cannot read Authenticode CMS parameter');
end;

procedure CheckApprovedSigner(Cert: PCCERT_CONTEXT; const DER: TBytes; const Pin: string);
var
  Hash: array[0..31] of Byte;
  Size: DWORD;
  I: Integer;
  Actual: string;
  Usage: Byte;
  UsageData: TBytes;
  EKU: PCERT_ENHKEY_USAGE;
  CodeSigning: Boolean;
begin
  Require(Cert <> nil, 'Missing CMS signer');
  if Length(DER) <> 0 then
    Require((Cert^.cbCertEncoded = DWORD(Length(DER))) and
      CompareMem(Cert^.pbCertEncoded, @DER[0], Length(DER)), 'CMS signer is not the approved certificate');
  Size := SizeOf(Hash);
  Require(CryptHashCertificate(0, Sha256Algorithm, 0, Cert^.pbCertEncoded,
    Cert^.cbCertEncoded, @Hash[0], Size) and (Size = SizeOf(Hash)), 'Cannot compute signer SHA256');
  Actual := '';
  for I := Low(Hash) to High(Hash) do Actual := Actual + IntToHex(Hash[I], 2);
  RequireAuthorizedSigner(LowerCase(Actual), Pin);
  if Length(DER) <> 0 then
  begin
    Require(CertCompareCertificateName(X509_ASN_ENCODING, @Cert^.pCertInfo^.Issuer,
      @Cert^.pCertInfo^.Subject), 'Approved certificate is not self-issued');
    Require(CryptVerifyCertificateSignatureEx(0, X509_ASN_ENCODING, CRYPT_VERIFY_CERT_SIGN_SUBJECT_CERT,
      Cert, CRYPT_VERIFY_CERT_SIGN_ISSUER_CERT, Cert, 0, nil), 'Invalid certificate self-signature');
  end;
  Require(CertVerifyTimeValidity(nil, Cert^.pCertInfo) = 0, 'Certificate is outside its validity period');
  Size := 0;
  Require(CertGetEnhancedKeyUsage(Cert, CERT_FIND_EXT_ONLY_ENHKEY_USAGE_FLAG, nil, Size) and
    (Size >= SizeOf(CERT_ENHKEY_USAGE)) and (Size <= MaxSignature), 'Missing certificate EKU');
  SetLength(UsageData, Size);
  EKU := PCERT_ENHKEY_USAGE(@UsageData[0]);
  Require(CertGetEnhancedKeyUsage(Cert, CERT_FIND_EXT_ONLY_ENHKEY_USAGE_FLAG, EKU, Size),
    'Cannot decode certificate EKU');
  CodeSigning := False;
  for I := 0 to Integer(EKU^.cUsageIdentifier) - 1 do
    if StrComp(PPAnsiChar(EKU^.rgpszUsageIdentifier)[I], CodeSigningOID) = 0 then
      CodeSigning := True;
  Require(CodeSigning, 'Code Signing EKU required');
  if CertFindExtension(szOID_KEY_USAGE, Cert^.pCertInfo^.cExtension, Cert^.pCertInfo^.rgExtension) <> nil then
    Require(CertGetIntendedKeyUsage(X509_ASN_ENCODING, Cert^.pCertInfo, @Usage, SizeOf(Usage)) and
      ((Usage and CERT_DIGITAL_SIGNATURE_KEY_USAGE) <> 0), 'Certificate requires digitalSignature key usage');
end;

procedure CheckIsolatedImage(Installer: THandle; const ApprovedDER: TBytes;
  const ExpectedSignerSHA256: string);
var
  Subject: TSIPSubjectInfo;
  SubjectType: TGUID;
  Count, Index, Size, I: DWORD;
  Header: TPECertificateHeader;
  Encoded, Value, IndirectBuffer: TBytes;
  Blob: CRYPT_DATA_BLOB;
  Msg: HCRYPTMSG;
  Cert: PCCERT_CONTEXT;
  Signer: PCMSG_SIGNER_INFO;
  Attr: PCRYPT_ATTRIBUTE;
  Indirect: PSIPIndirectData;
begin
  Require((SizeOf(TSIPSubjectInfo) = 80) and (SizeOf(TSIPIndirectData) = 32), 'Unexpected Win32 SIP layout');
  Require(SIPSubject(nil, Installer, SubjectType) and IsEqualGUID(SubjectType, PETypedSubject),
    'Installer is not a supported PE');
  Count := 0;
  Index := 0;
  Require(ImageEnumerateCertificates(Installer, AllPECertificateTypes, Count, @Index, 1) and
    (Count = 1), 'Exactly one PE certificate entry is required');
  Size := 0;
  SetLastError(0);
  Require(not ImageGetCertificateData(Installer, Index, nil, Size) and
    (GetLastError = ERROR_INSUFFICIENT_BUFFER) and (Size > SizeOf(Header)) and
    (Size <= MaxSignature), 'Invalid PE certificate size');
  SetLength(Encoded, Size);
  Require(ImageGetCertificateData(Installer, Index, PWinCertificate(@Encoded[0]), Size),
    'Cannot read PE certificate entry');
  Move(Encoded[0], Header, SizeOf(Header));
  Require((Header.Length > SizeOf(Header)) and (Header.Length <= DWORD(Length(Encoded))) and
    (Header.Revision = $0200) and (Header.Kind = PKCSSignedDataCertificate), 'Unsupported PE certificate entry');
  Blob.cbData := Header.Length - SizeOf(Header);
  Blob.pbData := @Encoded[SizeOf(Header)];
  Msg := nil;
  Require(CryptQueryObject(CERT_QUERY_OBJECT_BLOB, @Blob, CERT_QUERY_CONTENT_FLAG_PKCS7_SIGNED,
    CERT_QUERY_FORMAT_FLAG_BINARY, 0, nil, nil, nil, nil, @Msg, nil), 'Invalid embedded Authenticode CMS');
  try
    Size := SizeOf(Count);
    Require(CryptMsgGetParam(Msg, CMSG_SIGNER_COUNT_PARAM, 0, @Count, Size) and
      (Size = SizeOf(Count)) and (Count = 1), 'Exactly one Authenticode CMS signer is required');
    Size := SizeOf(Count);
    Require(CryptMsgGetParam(Msg, CMSG_CERT_COUNT_PARAM, 0, @Count, Size) and
      (Size = SizeOf(Count)) and (Count = 1), 'Exactly one embedded CMS certificate is required');
    Value := MessageData(Msg, CMSG_INNER_CONTENT_TYPE_PARAM);
    Require(Value[High(Value)] = 0, 'Invalid Authenticode content type');
    Require(StrComp(PAnsiChar(@Value[0]), IndirectOID) = 0, 'Unexpected Authenticode CMS content type');
    Value := MessageData(Msg, CMSG_SIGNER_INFO_PARAM);
    Require(Length(Value) >= SizeOf(CMSG_SIGNER_INFO), 'Truncated CMS signer');
    Signer := PCMSG_SIGNER_INFO(@Value[0]);
    Require(StrComp(Signer^.HashAlgorithm.pszObjId, SHA256OID) = 0, 'CMS signer digest must be SHA256');
    Attr := Signer^.UnauthAttrs.rgAttr;
    for I := 1 to Signer^.UnauthAttrs.cAttr do
    begin
      // Timestamp attributes are never used to extend certificate validity.
      Require((StrComp(Attr^.pszObjId, '1.2.840.113549.1.9.6') = 0) or
        (StrComp(Attr^.pszObjId, '1.3.6.1.4.1.311.3.3.1') = 0), 'Unsupported or nested CMS signature');
      Inc(Attr);
    end;
    Cert := nil;
    Require(CryptMsgGetAndVerifySigner(Msg, 0, nil, 0, @Cert, nil), 'CMS signature verification failed');
    try
      CheckApprovedSigner(Cert, ApprovedDER, ExpectedSignerSHA256);
    finally
      CertFreeCertificateContext(Cert);
    end;
    Value := MessageData(Msg, CMSG_CONTENT_PARAM);
    Size := 0;
    Require(CryptDecodeObject(Encoding, IndirectOID, @Value[0], Length(Value), 0, nil, Size) and
      (Size >= SizeOf(TSIPIndirectData)) and (Size <= MaxSignature), 'Invalid Authenticode indirect data');
    SetLength(IndirectBuffer, Size);
    Indirect := PSIPIndirectData(@IndirectBuffer[0]);
    Require(CryptDecodeObject(Encoding, IndirectOID, @Value[0], Length(Value), 0, Indirect, Size),
      'Cannot decode Authenticode indirect data');
    Require((StrComp(Indirect^.Data.pszObjId, PEImageOID) = 0) and
      (StrComp(Indirect^.DigestAlgorithm.pszObjId, SHA256OID) = 0) and
      (Indirect^.Digest.cbData = 32), 'Expected a SHA256 Authenticode PE digest');
    FillChar(Subject, SizeOf(Subject), 0);
    Subject.Size := SizeOf(Subject);
    Subject.SubjectType := @SubjectType;
    Subject.FileHandle := Installer;
    Subject.EncodingType := Encoding;
    Require(SIPVerify(Subject, Indirect), 'Authenticode PE digest verification failed');
  finally
    CryptMsgClose(Msg);
  end;
end;

procedure CheckIsolatedInstaller(Installer: THandle; const ApprovedDER: TBytes;
  const ExpectedFileSHA256, ExpectedSignerSHA256: string);
begin
  Require((Length(ApprovedDER) > 0) and (Length(ApprovedDER) <= 65536), 'Missing approved DER certificate');
  Require((Length(ExpectedFileSHA256) = 64) and SameText(FileSHA256(Installer), ExpectedFileSHA256),
    'Installer SHA256 mismatch');
  CheckIsolatedImage(Installer, ApprovedDER, ExpectedSignerSHA256);
end;

procedure CheckPinnedEngine(Image: THandle; const ExpectedSignerSHA256: string);
begin
  // The trusted WAPT manifest authorizes this exact signing certificate.
  CheckIsolatedImage(Image, nil, ExpectedSignerSHA256);
end;

procedure CheckIsolatedInstallerFromHandles(Image, Certificate: THandle;
  const ExpectedFileSHA256, ExpectedSignerSHA256: string);
var
  Data: TBytes;
  Size, ReadCount, HighSize: DWORD;
begin
  Require(SetFilePointer(Certificate, 0, nil, FILE_BEGIN) = 0, 'Cannot seek approved DER');
  HighSize := 0;
  Size := GetFileSize(Certificate, @HighSize);
  Require((HighSize = 0) and (Size > 0) and (Size <= 65536), 'Invalid DER size');
  SetLength(Data, Size);
  Require(ReadFile(Certificate, Data[0], Size, ReadCount, nil) and (ReadCount = Size),
    'Cannot read approved DER');
  CheckIsolatedInstaller(Image, Data, ExpectedFileSHA256, ExpectedSignerSHA256);
end;

procedure CheckIsolatedInstallerFiles(const ImagePath, CertificatePath: UnicodeString;
  const ExpectedFileSHA256, ExpectedSignerSHA256: string);
var
  Image, Certificate: THandle;

  function OpenReadLocked(const Path: UnicodeString): THandle;
  begin
    CheckLocalPath(Path);
    Result := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil,
      OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, 0);
    if Result = INVALID_HANDLE_VALUE then RaiseLastOSError;
  end;

begin
  Image := OpenReadLocked(ImagePath);
  try
    Certificate := OpenReadLocked(CertificatePath);
    try
      CheckIsolatedInstallerFromHandles(Image, Certificate, ExpectedFileSHA256, ExpectedSignerSHA256);
    finally
      CloseHandle(Certificate);
    end;
  finally
    CloseHandle(Image);
  end;
end;

end.
