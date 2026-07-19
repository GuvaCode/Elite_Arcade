unit uRadio;
{$mode ObjFPC}{$H+}
interface
uses
  RayLib, RayMath, Classes, SysUtils, Math, GameSounds;

const
  RADIO_MAX_SOUNDS = 39;
  RADIO_MIN_INTERVAL = 8.0;
  RADIO_MAX_INTERVAL = 25.0;
  RADIO_MAX_DISTANCE = 200.0;
  RADIO_BASE_VOLUME = 0.5;

type
  TRadioChatter = class
  private
    FSounds: array[0..RADIO_MAX_SOUNDS-1] of TSound;
    FSoundCount: Integer;
    FNextPlayTime: Single;
    FCurrentSound: Integer;
    FPlaying: Boolean;
    FBasePath: string;
    procedure LoadSounds;
    procedure PickNextSound;
    procedure ScheduleNextPlay;
  public
    constructor Create(const ABasePath: string);
    destructor Destroy; override;
    procedure Update(NearestSourcePos: TVector3; PlayerPos: TVector3; DeltaTime: Single);
  end;

implementation

constructor TRadioChatter.Create(const ABasePath: string);
begin
  inherited Create;
  FBasePath := ABasePath;
  FSoundCount := 0;
  FCurrentSound := -1;
  FPlaying := False;
  FNextPlayTime := 3.0 + Random * 5.0;
  LoadSounds;
end;

destructor TRadioChatter.Destroy;
var
  i: Integer;
begin
  for i := 0 to FSoundCount - 1 do
    if FSounds[i].frameCount > 0 then
      UnloadSound(FSounds[i]);
  inherited Destroy;
end;

procedure TRadioChatter.LoadSounds;
var
  SR: TSearchRec;
  i: Integer;
  files: array of string;
  logMsg: string;
begin
  SetLength(files, 0);
  if FindFirst(FBasePath + '*.ogg', faAnyFile, SR) = 0 then
  begin
    repeat
      SetLength(files, Length(files) + 1);
      files[High(files)] := FBasePath + SR.Name;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;

  FSoundCount := Min(Length(files), RADIO_MAX_SOUNDS);
  for i := 0 to FSoundCount - 1 do
  begin
    FSounds[i] := LoadSound(PChar(files[i]));
    if FSounds[i].frameCount > 0 then
    begin
      logMsg := 'Radio: loaded ' + files[i];
      TraceLog(LOG_INFO, PChar(logMsg));
    end
    else
    begin
      logMsg := 'Radio: failed to load ' + files[i];
      TraceLog(LOG_WARNING, PChar(logMsg));
    end;
  end;

  logMsg := Format('Radio: loaded %d/%d sounds', [FSoundCount, Length(files)]);
  TraceLog(LOG_INFO, PChar(logMsg));
end;

procedure TRadioChatter.PickNextSound;
begin
  if FSoundCount = 0 then Exit;
  FCurrentSound := Random(FSoundCount);
end;

procedure TRadioChatter.ScheduleNextPlay;
begin
  FNextPlayTime := RADIO_MIN_INTERVAL + Random * (RADIO_MAX_INTERVAL - RADIO_MIN_INTERVAL);
end;

procedure TRadioChatter.Update(NearestSourcePos: TVector3; PlayerPos: TVector3; DeltaTime: Single);
var
  volume, dist: Single;
begin
  if FSoundCount = 0 then Exit;

  FNextPlayTime := FNextPlayTime - DeltaTime;

  if (FNextPlayTime <= 0) and not FPlaying then
  begin
    PickNextSound;
    if (FCurrentSound >= 0) and (FSounds[FCurrentSound].frameCount > 0) then
    begin
      PlaySound(FSounds[FCurrentSound]);
      FPlaying := True;
    end;
    ScheduleNextPlay;
  end;

  if FPlaying and (FCurrentSound >= 0) then
  begin
    if not IsSoundPlaying(FSounds[FCurrentSound]) then
    begin
      FPlaying := False;
      FCurrentSound := -1;
    end;
  end;

  if FPlaying and (FCurrentSound >= 0) then
  begin
    dist := Vector3Distance(PlayerPos, NearestSourcePos);
    volume := RADIO_BASE_VOLUME * (1.0 - Min(Max(dist / RADIO_MAX_DISTANCE, 0.0), 1.0));
    volume := Max(volume, 0.02) * FXSoundVolume;
    SetSoundVolume(FSounds[FCurrentSound], volume);
  end;
end;

end.
