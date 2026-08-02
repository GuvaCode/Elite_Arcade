unit uequipment;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils;

const
  MAX_EQUIPMENT = 32;
  MAX_SHIPS = 8;
  MAX_MISSILES = 4;
  PASSENGER_BERTH_SPACE = 5;

type
  TEquipmentType = (
    eqNone,
    eqLaserPulse, eqLaserBeam, eqLaserMining, eqLaserMilitary,
    eqShieldBooster, eqShieldEnhancer,
    eqEnergyUnit, eqNavalEnergyUnit,
    eqECM, eqFuelScoops, eqFuelInjectors,
    eqMissile, eqHardenedMissile,
    eqCargoBay, eqEscapePod,
    eqDockingComputer, eqGalacticHyperdrive,
    eqPassengerBerth, eqCloakingDevice
  );

  TEquipmentSlot = (
    esWeaponForward, esWeaponAft, esWeaponPort, esWeaponStarboard,
    esInternal
  );

  TEquipment = record
    ID: TEquipmentType;
    Slot: TEquipmentSlot;
    Name: string[40];
    Description: string[100];
    TechLevel: Integer;
    Price: Integer;
    Damageable: Boolean;
    Damaged: Boolean;
    Installed: Boolean;
  end;

  TLaserType = (
    ltNone, ltPulse, ltBeam, ltMining, ltMilitary
  );

  TShipDefinition = record
    ID: Integer;
    Name: string[30];
    ModelPath: string[60];
    BasePrice: Integer;
    TechLevel: Integer;
    MaxShield: Single;
    MaxHull: Single;
    MaxSpeed: Single;
    ShieldRechargeRate: Single;
    EnergyRechargeRate: Single;
    CargoCapacity: Integer;
    MissilePylons: Integer;
    BaseLaser: TLaserType;
    FrontWeaponSlot: Boolean;
    RearWeaponSlot: Boolean;
    SideWeaponSlots: Boolean;
    CapsuleHeight: Single;
    CapsuleRadius: Single;
    EngineIndex: Integer;
    InitialMissiles: Integer;
    Description: string[100];
    Hyperspace: Boolean;
  end;

  TPassengerContract = record
    Name: string[40];
    Species: string[30];
    StartPlanet: Integer;
    DestPlanet: Integer;
    Deadline: Double;
    Fee: Integer;
    Advance: Integer;
    Risk: Integer;
    Active: Boolean;
  end;

  TShipRating = (
    ratHarmless, ratMostlyHarmless, ratPoor, ratAverage,
    ratAboveAverage, ratCompetent, ratDangerous, ratDeadly, ratElite
  );

var
  EquipmentDefs: array[TEquipmentType] of TEquipment;
  ShipDefs: array[0..MAX_SHIPS - 1] of TShipDefinition;
  ShipDefCount: Integer;

procedure InitEquipmentDefs;
procedure InitShipDefs;
function GetEquipmentName(ID: TEquipmentType): string;
function GetEquipmentPrice(ID: TEquipmentType): Integer;
function GetEquipmentTechLevel(ID: TEquipmentType): Integer;
function GetShipDef(ShipIndex: Integer): TShipDefinition;
function FindShipDefByName(const Name: string): Integer;
function ShipClassToDefIndex(AShipClass: Integer): Integer;
function GetRatingName(Rating: TShipRating): string;
function RatingFromKills(Kills: Integer): TShipRating;

implementation

procedure InitEquipmentDefs;

  procedure SetEq(ID: TEquipmentType; AName: string; ADesc: string;
    ATech: Integer; APrice: Integer; ASlot: TEquipmentSlot; ADamageable: Boolean);
  begin
    EquipmentDefs[ID].ID := ID;
    EquipmentDefs[ID].Name := AName;
    EquipmentDefs[ID].Description := ADesc;
    EquipmentDefs[ID].TechLevel := ATech;
    EquipmentDefs[ID].Price := APrice;
    EquipmentDefs[ID].Slot := ASlot;
    EquipmentDefs[ID].Damageable := ADamageable;
    EquipmentDefs[ID].Damaged := False;
    EquipmentDefs[ID].Installed := False;
  end;

begin
  SetEq(eqNone, 'Remove', 'Remove equipment', 0, 0, esInternal, False);
  SetEq(eqLaserPulse, 'Pulse Laser', 'Basic pulse laser', 3, 4000, esWeaponForward, True);
  SetEq(eqLaserBeam, 'Beam Laser', 'Rapid cycle beam laser', 4, 10000, esWeaponForward, True);
  SetEq(eqLaserMining, 'Mining Laser', 'Mining laser for asteroids', 10, 8000, esWeaponForward, True);
  SetEq(eqLaserMilitary, 'Military Laser', 'Military grade laser', 10, 60000, esWeaponForward, True);
  SetEq(eqShieldBooster, 'Shield Booster', 'Increases shield by 50%', 10, 60000, esInternal, True);
  SetEq(eqShieldEnhancer, 'Shield Enhancer', 'Increases shield by 100%', 12, 150000, esInternal, True);
  SetEq(eqEnergyUnit, 'Extra Energy Unit', 'Faster energy recharge x1.8', 8, 15000, esInternal, True);
  SetEq(eqNavalEnergyUnit, 'Naval Energy Unit', 'Military energy unit x2.6', 13, 500000, esInternal, True);
  SetEq(eqECM, 'E.C.M. System', 'Destroys incoming missiles', 2, 6000, esInternal, True);
  SetEq(eqFuelScoops, 'Fuel Scoops', 'Collect fuel from stars', 5, 5250, esInternal, False);
  SetEq(eqFuelInjectors, 'Fuel Injectors', 'Boost speed using fuel', 10, 6000, esInternal, False);
  SetEq(eqMissile, 'Missile', 'Homing missile', 1, 30, esInternal, False);
  SetEq(eqHardenedMissile, 'Hardened Missile', 'ECM-resistant missile', 9, 3500, esInternal, False);
  SetEq(eqCargoBay, 'Large Cargo Bay', 'Extra 35t cargo space', 1, 4000, esInternal, False);
  SetEq(eqEscapePod, 'Escape Pod', 'Emergency escape capsule', 6, 10000, esInternal, False);
  SetEq(eqDockingComputer, 'Docking Computer', 'Auto-docking system', 9, 15000, esInternal, True);
  SetEq(eqGalacticHyperdrive, 'Galactic Hyperdrive', 'Inter-galactic travel', 10, 50000, esInternal, False);
  SetEq(eqPassengerBerth, 'Passenger Berth', '5t cargo space for passenger', 5, 8250, esInternal, False);
  SetEq(eqCloakingDevice, 'Cloaking Device', 'Invisibility device', 15, 500000, esInternal, True);
end;

procedure InitShipDefs;
var
  I: Integer;
begin
  ShipDefCount := 7;

  I := 0;
  ShipDefs[I].ID := I;
  ShipDefs[I].Name := 'Cobra Mk3';
  ShipDefs[I].ModelPath := 'data/models/ships/cobra_mk3.glb';
  ShipDefs[I].BasePrice := 0;
  ShipDefs[I].TechLevel := 5;
  ShipDefs[I].MaxShield := 160;
  ShipDefs[I].MaxHull := 256;
  ShipDefs[I].MaxSpeed := 35;
  ShipDefs[I].ShieldRechargeRate := 4.0;
  ShipDefs[I].EnergyRechargeRate := 2.0;
  ShipDefs[I].CargoCapacity := 20;
  ShipDefs[I].MissilePylons := 3;
  ShipDefs[I].BaseLaser := ltPulse;
  ShipDefs[I].FrontWeaponSlot := True;
  ShipDefs[I].RearWeaponSlot := True;
  ShipDefs[I].SideWeaponSlots := True;
  ShipDefs[I].CapsuleHeight := 0.3;
  ShipDefs[I].CapsuleRadius := 0.3;
  ShipDefs[I].EngineIndex := 2;
  ShipDefs[I].InitialMissiles := 3;
  ShipDefs[I].Description := 'Reliable multi-role fighter. Popular with traders and pirates alike.';
  ShipDefs[I].Hyperspace := True;

  Inc(I);
  ShipDefs[I].ID := I;
  ShipDefs[I].Name := 'Asp Mk2';
  ShipDefs[I].ModelPath := 'data/models/ships/asp_mk2.glb';
  ShipDefs[I].BasePrice := 0;
  ShipDefs[I].TechLevel := 7;
  ShipDefs[I].MaxShield := 192;
  ShipDefs[I].MaxHull := 350;
  ShipDefs[I].MaxSpeed := 40;
  ShipDefs[I].ShieldRechargeRate := 4.0;
  ShipDefs[I].EnergyRechargeRate := 3.0;
  ShipDefs[I].CargoCapacity := 15;
  ShipDefs[I].MissilePylons := 3;
  ShipDefs[I].BaseLaser := ltPulse;
  ShipDefs[I].FrontWeaponSlot := True;
  ShipDefs[I].RearWeaponSlot := False;
  ShipDefs[I].SideWeaponSlots := True;
  ShipDefs[I].CapsuleHeight := 0.3;
  ShipDefs[I].CapsuleRadius := 0.2;
  ShipDefs[I].EngineIndex := 2;
  ShipDefs[I].InitialMissiles := 1;
  ShipDefs[I].Description := 'Fast and agile. Favourite of the bounty hunters.';
  ShipDefs[I].Hyperspace := True;

  Inc(I);
  ShipDefs[I].ID := I;
  ShipDefs[I].Name := 'Fer-de-Lance';
  ShipDefs[I].ModelPath := 'data/models/ships/ferdelance.glb';
  ShipDefs[I].BasePrice := 0;
  ShipDefs[I].TechLevel := 9;
  ShipDefs[I].MaxShield := 192;
  ShipDefs[I].MaxHull := 150;
  ShipDefs[I].MaxSpeed := 30;
  ShipDefs[I].ShieldRechargeRate := 4.5;
  ShipDefs[I].EnergyRechargeRate := 3.5;
  ShipDefs[I].CargoCapacity := 10;
  ShipDefs[I].MissilePylons := 2;
  ShipDefs[I].BaseLaser := ltBeam;
  ShipDefs[I].FrontWeaponSlot := True;
  ShipDefs[I].RearWeaponSlot := False;
  ShipDefs[I].SideWeaponSlots := True;
  ShipDefs[I].CapsuleHeight := 0.6;
  ShipDefs[I].CapsuleRadius := 0.2;
  ShipDefs[I].EngineIndex := 0;
  ShipDefs[I].InitialMissiles := 2;
  ShipDefs[I].Description := 'Luxury vessel with heavy firepower. Designed for combat.';
  ShipDefs[I].Hyperspace := True;

  Inc(I);
  ShipDefs[I].ID := I;
  ShipDefs[I].Name := 'Krait';
  ShipDefs[I].ModelPath := 'data/models/ships/krait.glb';
  ShipDefs[I].BasePrice := 0;
  ShipDefs[I].TechLevel := 6;
  ShipDefs[I].MaxShield := 192;
  ShipDefs[I].MaxHull := 250;
  ShipDefs[I].MaxSpeed := 30;
  ShipDefs[I].ShieldRechargeRate := 2.5;
  ShipDefs[I].EnergyRechargeRate := 2.0;
  ShipDefs[I].CargoCapacity := 25;
  ShipDefs[I].MissilePylons := 4;
  ShipDefs[I].BaseLaser := ltPulse;
  ShipDefs[I].FrontWeaponSlot := True;
  ShipDefs[I].RearWeaponSlot := True;
  ShipDefs[I].SideWeaponSlots := True;
  ShipDefs[I].CapsuleHeight := 1.6;
  ShipDefs[I].CapsuleRadius := 0.6;
  ShipDefs[I].EngineIndex := 0;
  ShipDefs[I].InitialMissiles := 0;
  ShipDefs[I].Description := 'Light interceptor favoured by pirates.';
  ShipDefs[I].Hyperspace := False;

  Inc(I);
  ShipDefs[I].ID := I;
  ShipDefs[I].Name := 'Python';
  ShipDefs[I].ModelPath := 'data/models/ships/python.glb';
  ShipDefs[I].BasePrice := 0;
  ShipDefs[I].TechLevel := 10;
  ShipDefs[I].MaxShield := 224;
  ShipDefs[I].MaxHull := 450;
  ShipDefs[I].MaxSpeed := 20;
  ShipDefs[I].ShieldRechargeRate := 2.5;
  ShipDefs[I].EnergyRechargeRate := 2.5;
  ShipDefs[I].CargoCapacity := 55;
  ShipDefs[I].MissilePylons := 6;
  ShipDefs[I].BaseLaser := ltBeam;
  ShipDefs[I].FrontWeaponSlot := True;
  ShipDefs[I].RearWeaponSlot := True;
  ShipDefs[I].SideWeaponSlots := True;
  ShipDefs[I].CapsuleHeight := 0.8;
  ShipDefs[I].CapsuleRadius := 0.3;
  ShipDefs[I].EngineIndex := 1;
  ShipDefs[I].InitialMissiles := 1;
  ShipDefs[I].Description := 'Massive trader. Bulk carrier with room for everything.';
  ShipDefs[I].Hyperspace := True;

  Inc(I);
  ShipDefs[I].ID := I;
  ShipDefs[I].Name := 'Viper';
  ShipDefs[I].ModelPath := 'data/models/ships/viper.glb';
  ShipDefs[I].BasePrice := 0;
  ShipDefs[I].TechLevel := 8;
  ShipDefs[I].MaxShield := 128;
  ShipDefs[I].MaxHull := 180;
  ShipDefs[I].MaxSpeed := 32;
  ShipDefs[I].ShieldRechargeRate := 4.0;
  ShipDefs[I].EnergyRechargeRate := 4.0;
  ShipDefs[I].CargoCapacity := 5;
  ShipDefs[I].MissilePylons := 2;
  ShipDefs[I].BaseLaser := ltBeam;
  ShipDefs[I].FrontWeaponSlot := True;
  ShipDefs[I].RearWeaponSlot := False;
  ShipDefs[I].SideWeaponSlots := False;
  ShipDefs[I].CapsuleHeight := 0.2;
  ShipDefs[I].CapsuleRadius := 0.2;
  ShipDefs[I].EngineIndex := 1;
  ShipDefs[I].InitialMissiles := 0;
  ShipDefs[I].Description := 'Galactic cooperative police interceptor.';
  ShipDefs[I].Hyperspace := False;

  Inc(I);
  ShipDefs[I].ID := I;
  ShipDefs[I].Name := 'Adder';
  ShipDefs[I].ModelPath := 'data/models/ships/adder.glb';
  ShipDefs[I].BasePrice := 0;
  ShipDefs[I].TechLevel := 3;
  ShipDefs[I].MaxShield := 120;
  ShipDefs[I].MaxHull := 120;
  ShipDefs[I].MaxSpeed := 24;
  ShipDefs[I].ShieldRechargeRate := 4.0;
  ShipDefs[I].EnergyRechargeRate := 1.5;
  ShipDefs[I].CargoCapacity := 15;
  ShipDefs[I].MissilePylons := 1;
  ShipDefs[I].BaseLaser := ltPulse;
  ShipDefs[I].FrontWeaponSlot := True;
  ShipDefs[I].RearWeaponSlot := False;
  ShipDefs[I].SideWeaponSlots := False;
  ShipDefs[I].CapsuleHeight := 0.2;
  ShipDefs[I].CapsuleRadius := 0.2;
  ShipDefs[I].EngineIndex := 0;
  ShipDefs[I].InitialMissiles := 1;
  ShipDefs[I].Description := 'Cheap and cheerful. A good first ship.';
  ShipDefs[I].Hyperspace := True;

  for I := 0 to ShipDefCount - 1 do
    ShipDefs[I].BasePrice := ShipDefs[I].TechLevel * 4000 + ShipDefs[I].CargoCapacity * 100 +
      Round(ShipDefs[I].MaxHull + ShipDefs[I].MaxShield) * 2;
end;

function GetEquipmentName(ID: TEquipmentType): string;
begin
  if (ID >= Low(TEquipmentType)) and (ID <= High(TEquipmentType)) then
    Result := EquipmentDefs[ID].Name
  else
    Result := 'Unknown';
end;

function GetEquipmentPrice(ID: TEquipmentType): Integer;
begin
  if (ID >= Low(TEquipmentType)) and (ID <= High(TEquipmentType)) then
    Result := EquipmentDefs[ID].Price
  else
    Result := 0;
end;

function GetEquipmentTechLevel(ID: TEquipmentType): Integer;
begin
  if (ID >= Low(TEquipmentType)) and (ID <= High(TEquipmentType)) then
    Result := EquipmentDefs[ID].TechLevel
  else
    Result := 0;
end;

function GetShipDef(ShipIndex: Integer): TShipDefinition;
begin
  if (ShipIndex >= 0) and (ShipIndex < ShipDefCount) then
    Result := ShipDefs[ShipIndex]
  else
    FillChar(Result, SizeOf(Result), 0);
end;

function FindShipDefByName(const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to ShipDefCount - 1 do
    if ShipDefs[I].Name = Name then
      Exit(I);
end;

function ShipClassToDefIndex(AShipClass: Integer): Integer;
const
  ClassToDef: array[0..7] of Integer = (6, 0, 1, 2, 3, 4, 5, -1);
begin
  if (AShipClass >= 0) and (AShipClass <= 7) then
    Result := ClassToDef[AShipClass]
  else
    Result := -1;
end;

function GetRatingName(Rating: TShipRating): string;
begin
  case Rating of
    ratHarmless:       Result := 'Harmless';
    ratMostlyHarmless: Result := 'Mostly Harmless';
    ratPoor:           Result := 'Poor';
    ratAverage:        Result := 'Average';
    ratAboveAverage:   Result := 'Above Average';
    ratCompetent:      Result := 'Competent';
    ratDangerous:      Result := 'Dangerous';
    ratDeadly:         Result := 'Deadly';
    ratElite:          Result := 'Elite';
  else
    Result := 'Unknown';
  end;
end;

function RatingFromKills(Kills: Integer): TShipRating;
begin
  if Kills >= 6400 then Result := ratElite
  else if Kills >= 2560 then Result := ratDeadly
  else if Kills >= 512 then Result := ratDangerous
  else if Kills >= 256 then Result := ratCompetent
  else if Kills >= 64 then Result := ratAboveAverage
  else if Kills >= 16 then Result := ratAverage
  else if Kills >= 8 then Result := ratPoor
  else if Kills >= 2 then Result := ratMostlyHarmless
  else Result := ratHarmless;
end;

end.
