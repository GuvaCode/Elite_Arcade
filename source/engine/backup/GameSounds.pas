unit GameSounds;

{$mode ObjFPC}{$H+}

interface

uses
  RayLib, RayMath;

const
  MAX_LASER_SOUND = 10;
  MAX_HIT_SOUND = 10;

  SoundFiles: array[0..11] of string = (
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
    'data/sound/bgs-c_cargo_jet.ogg'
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
  CountdownSounds: array[0..8] of TSound;
  FXSoundVolume: Single;

procedure LoadAllSounds;
procedure UnloadAllSounds;
procedure SetFXVolume(Volume: Integer);

implementation

procedure LoadAllSounds;
var
  i: Integer;
begin
  for i := 0 to 11 do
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

  for i := 0 to 8 do
    UnloadSound(CountdownSounds[i]);
end;

procedure SetFXVolume(Volume: Integer);
var
  i: Integer;
  vol: Single;
begin
  vol := Clamp(Volume / 100.0, 0.0, 1.0);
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

  for i := 0 to 8 do
    SetSoundVolume(CountdownSounds[i], vol);
end;

initialization
  FXSoundVolume := 1.0;

end.
