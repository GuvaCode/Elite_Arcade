unit GameSounds;

{$mode ObjFPC}{$H+}

interface

uses
  RayLib, RayMath, SysUtils, jsontools;

const
  MAX_LASER_SOUND = 10;
  MAX_HIT_SOUND = 10;

  MusicFiles: array[0..29] of string = (
    'data/music/Abandoned Outpost (Loop).ogg',
    'data/music/Entering the Void (Loop).ogg',
    'data/music/Approaching the Singularity (Loop).ogg',
    'data/music/Lost Signal (Loop).ogg',
    'data/music/Beyond the Star Gate (Loop).ogg',
    'data/music/Signal from Beyond (Loop).ogg',
    'data/music/Awakening the Relic (Loop).ogg',
    'data/music/Lost Star System (Loop).ogg',
    'data/music/Ruins of Tomorrow (Loop).ogg',
    'data/music/Edge of the Galaxy (Loop).ogg',
    'data/music/Awakening Station (Loop).ogg',
    'data/music/Before the Warp (Loop).ogg',
    'data/music/Echoes from the Station (Loop).ogg',
    'data/music/Beneath Alien Skies (Loop).ogg',
    'data/music/Collapse of the Core (Loop).ogg',
    'data/music/Fractured Space-Time (Loop).ogg',
    'data/music/The Long Jump (Loop).ogg',
    'data/music/Through the Wormhole (Loop).ogg',
    'data/music/Breach the Horizon (Loop).ogg',
    'data/music/Scanning the Unknown (Loop).ogg',
    'data/music/Breach of the Voidline (Loop).ogg',
    'data/music/Abandoned Mining Zone (Loop).ogg',
    'data/music/Crossing Dead Space (Loop).ogg',
    'data/music/Power Down Sequence (Loop).ogg',
    'data/music/Signals Across (Loop).ogg',
    'data/music/Lights of the Megacity (Loop).ogg',
    'data/music/After the Starfall (Loop).ogg',
    'data/music/Orbital Scan (Loop).ogg',
    'data/music/Cryo Chamber (Loop).ogg',
    'data/music/Stellar Rift (Loop).ogg'
  );

  SoundFiles: array[0..12] of string = (
    'data/sound/bgs-m_fx_engineup1.ogg',
    'data/sound/bgs-m_fx_enginedown1.ogg',
    'data/sound/bgs-m_ambi_engine1.ogg',
    'data/sound/bgs-c_laser.ogg',
    'data/sound/bgs-c_hit.ogg',
    'data/sound/bgs-c_laserhits.ogg',
    'data/sound/bgs-c_energylow.ogg',
    'data/sound/bgs-c_cloak_fail.ogg',
    'data/sound/bgs-c_warning.ogg',
    'data/sound/bgs-c_hyp_abort.ogg',
    'data/sound/bgs-c_nosystem.ogg',
    'data/sound/bgs-c_cargo_jet.ogg',
    'data/sound/bgs-c_mis_launch.ogg'
  );

  CountdownFiles: array[0..8] of string = (
    'data/sound/jump/bgs-m_countdown_5.ogg',
    'data/sound/jump/bgs-m_countdown_4.ogg',
    'data/sound/jump/bgs-m_countdown_3.ogg',
    'data/sound/jump/bgs-m_countdown_2.ogg',
    'data/sound/jump/bgs-m_countdown_1.ogg',
    'data/sound/jump/bgs-m_countdown_0.ogg',
    'data/sound/jump/bgs-m_countdown_g.ogg',
    'data/sound/jump/bgs-m_countdown_h.ogg',
    'data/sound/jump/bgs-m_countdown_0.ogg'
  );

var
  EngineSound: array[0..1] of TSound;
  EngineAmbient: TMusic;
  LaserSound: array[0..MAX_LASER_SOUND-1] of TSound;
  ShipHit: TSound;
  LaserHit: TSound;
  EnergyLow: TSound;
  LaserOverheat: TSound;
  Warning: TSound;
  HypAbort: TSound;
  NoSystem: TSound;
  CargoJet: TSound;
  MissileLaunch: TSound;
  CountdownSounds: array[0..8] of TSound;
  FXSoundVolume: Single;

  // Фоновая музыка
  BackgroundMusic: TMusic;
  MusicVolume: Single;
  FLastMusicIndex: Integer;

procedure LoadAllSounds;
procedure UnloadAllSounds;
procedure SetFXVolume(Volume: Single);
procedure PlayRandomMusic;
procedure StopBackgroundMusic;
procedure SetMusicLevel(Volume: Single);
procedure UpdateBackgroundMusic;
procedure SaveMusicSettings;
procedure LoadMusicSettings;

implementation

procedure LoadAllSounds;
var
  i: Integer;
begin
  for i := 0 to 12 do
  begin
    case i of
      0: EngineSound[0] := LoadSound(PChar(SoundFiles[i]));
      1: EngineSound[1] := LoadSound(PChar(SoundFiles[i]));
      2: EngineAmbient := LoadMusicStream(PChar(SoundFiles[i]));
      3: LaserSound[0] := LoadSound(PChar(SoundFiles[i]));
      4: ShipHit := LoadSound(PChar(SoundFiles[i]));
      5: LaserHit := LoadSound(PChar(SoundFiles[i]));
      6: EnergyLow := LoadSound(PChar(SoundFiles[i]));
      7: LaserOverheat := LoadSound(PChar(SoundFiles[i]));
      8: Warning := LoadSound(PChar(SoundFiles[i]));
      9: HypAbort := LoadSound(PChar(SoundFiles[i]));
     10: NoSystem := LoadSound(PChar(SoundFiles[i]));
     11: CargoJet := LoadSound(PChar(SoundFiles[i]));
     12: MissileLaunch := LoadSound(PChar(SoundFiles[i]));
    end;
  end;

  for i := 1 to MAX_LASER_SOUND - 1 do
    LaserSound[i] := LoadSoundAlias(LaserSound[0]);

  for i := 0 to 8 do
    CountdownSounds[i] := LoadSound(PChar(CountdownFiles[i]));


end;

procedure UnloadAllSounds;
var
  i: Integer;
begin
  for i := 0 to 1 do
    UnloadSound(EngineSound[i]);
  UnloadMusicStream(EngineAmbient);

  for i := 1 to MAX_LASER_SOUND - 1 do
    UnloadSoundAlias(LaserSound[i]);
  UnloadSound(LaserSound[0]);

  UnloadSound(ShipHit);
  UnloadSound(LaserHit);
  UnloadSound(EnergyLow);
  UnloadSound(LaserOverheat);
  UnloadSound(Warning);
  UnloadSound(HypAbort);
  UnloadSound(NoSystem);
  UnloadSound(CargoJet);
  UnloadSound(MissileLaunch);

  for i := 0 to 8 do
    UnloadSound(CountdownSounds[i]);
end;

procedure SetFXVolume(Volume: Single);
var
  i: Integer;
  vol: Single;
begin
  vol := Clamp(Volume, 0.0, 1.0);
  FXSoundVolume := vol;

  for i := 0 to 1 do
    SetSoundVolume(EngineSound[i], vol);

  for i := 0 to MAX_LASER_SOUND - 1 do
    SetSoundVolume(LaserSound[i], vol);

  SetSoundVolume(ShipHit, vol);
  SetSoundVolume(LaserHit, vol);
  SetSoundVolume(EnergyLow, vol);
  SetSoundVolume(LaserOverheat, vol);
  SetSoundVolume(Warning, vol);
  SetSoundVolume(HypAbort, vol);
  SetSoundVolume(NoSystem, vol);
  SetSoundVolume(CargoJet, vol);
  SetSoundVolume(MissileLaunch, vol);
  SetMusicVolume(EngineAmbient, vol);
  for i := 0 to 8 do
    SetSoundVolume(CountdownSounds[i], vol);
  SaveMusicSettings;
end;

procedure PlayRandomMusic;
var
  idx: Integer;
begin
  // Останавливаем предыдущую музыку
  if IsMusicStreamPlaying(BackgroundMusic) then
    StopMusicStream(BackgroundMusic);
  if BackgroundMusic.stream.buffer <> nil then
    UnloadMusicStream(BackgroundMusic);

  // Выбираем случайный трек, отличный от предыдущего
  repeat
    idx := Random(Length(MusicFiles));
  until (idx <> FLastMusicIndex) or (Length(MusicFiles) <= 1);

  FLastMusicIndex := idx;
  BackgroundMusic := LoadMusicStream(PChar(MusicFiles[idx]));
  BackgroundMusic.looping := True;
  SetMusicVolume(BackgroundMusic, MusicVolume);
  PlayMusicStream(BackgroundMusic);
end;

procedure StopBackgroundMusic;
begin
  if IsMusicStreamPlaying(BackgroundMusic) then
    StopMusicStream(BackgroundMusic);
end;

procedure SetMusicLevel(Volume: Single);
begin
  MusicVolume := Clamp(Volume, 0.0, 1.0);
  SetMusicVolume(BackgroundMusic, MusicVolume);
  SaveMusicSettings;
end;

procedure UpdateBackgroundMusic;
begin
  if IsMusicStreamPlaying(BackgroundMusic) then
    UpdateMusicStream(BackgroundMusic);
end;

procedure SaveMusicSettings;
var
  root: TJsonNode;
begin
  root := TJsonNode.Create;
  try
    root.Add('musicVolume', MusicVolume);
    root.Add('sfxVolume', FXSoundVolume);
    ForceDirectories('data/settings');
    root.SaveToFile('data/settings/audio.json');
  finally
    root.Free;
  end;
end;

procedure LoadMusicSettings;
var
  root, node: TJsonNode;
begin
  if not FileExists('data/settings/audio.json') then
    Exit;
  root := TJsonNode.Create;
  try
    root.LoadFromFile('data/settings/audio.json');
    node := root.Find('musicVolume');
    if node <> nil then
      MusicVolume := node.AsNumber;
    node := root.Find('sfxVolume');
    if node <> nil then
      FXSoundVolume := node.AsNumber;

   SetFXVolume(FXSoundVolume);

  finally
    root.Free;
  end;
end;

initialization
  FXSoundVolume := 1.0;
  MusicVolume := 0.5;
  FLastMusicIndex := -1;
  LoadMusicSettings;

end.
