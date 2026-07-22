unit uSpaceShip;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, raymath, math, r3d, SpaceEngine, global, particles, GameSounds, HudBars, raygui;

const
  MAX_IMPACTS = 16;
  SHIELD_RECHARGE_DELAY = 2.0;    // Задержка перед восстановлением после попадания
  SHIELD_DAMAGE_REDUCTION = 0.8;  // Щит поглощает 80% урона
  SHIELD_COLOR_ACTIVE : TColorB = (r: 0; g: 121; b: 241; a: 255);   // Blue
  SHIELD_COLOR_DEPLETED: TColorB = (r: 230; g: 41; b: 55; a: 255);  // Красноватый цвет при низком щите

  // Константы для эффекта смерти
  DEATH_FADE_DURATION = 1.5;        // Длительность эффекта смерти в секундах


const
  LASER_MAX_HEAT = 100.0;           // Максимальный перегрев
  LASER_COOLDOWN_RATE = 5.0;       // Скорость охлаждения в секунду

const
  UI_BAR_WIDTH = 150;
  UI_BAR_HEIGHT = 20;
  UI_BAR_PADDING = 20;
  UI_BAR_MARGIN_TOP = 10;
  UI_BAR_MARGIN_RIGHT = 20;


type
  TShipClass = (scCobraMk3, scAspMk2, scFerdelance, scKrait, scPython, scViper, scMissle);
  TShipRaiting =(Harmless, MostlyHarmless, Poor, Average, AboveAverage, Competent, Dangerous, Deadly, Elite);
  TShipLaserClass = (lcPulse, lcBeam,lcBeamSpecial, lcMining, lcMilitary);

  { TExplosionEffect - отдельный класс для взрыва }
  TExplosionEffect = class
  private
    FImpacts: array[0..15] of TLaserImpact;  // Массив эффектов взрыва
    FLifeTime: Single;                        // Время жизни взрыва
    FActive: Boolean;                         // Активен ли взрыв
    FPosition: TVector3;                      // Позиция взрыва
  public
    constructor Create(const APosition: TVector3; Color: TColorB; RangePoints: Single = 0.1);
    destructor Destroy; override;
    procedure Update(const DeltaTime: Single);
    procedure Draw;
    function IsAlive: Boolean;
    property Active: Boolean read FActive;
    property Position: TVector3 read FPosition;
  end;

  { TSpaceShip }
  TSpaceShip = class(TSpaceActor)
  private
    FEnergyTrail: Single;
    FLaserClass: TShipLaserClass;
    FLaserColor: TColorB;
    FShipClass: TShipClass;

    // Система щита и повреждений
    FShieldHealth: Single;           // Текущее здоровье щита
    FHullHealth: Single;             // Текущее здоровье корпуса
    FShieldRechargeTimer: Single;    // Таймер задержки восстановления щита
    FShieldActive: Boolean;          // Активен ли щит
    FShieldColor: TColorB;           // Цвет щита для визуализации
    FMaxShield: Single;              // Макс. щит (зависит от корабля)
    FShieldRechargeRate: Single;     // Скорость восстановления щита
    FMaxHull: Single;                // Макс. корпус (зависит от корабля)

    // Система смерти
    FDeathTimer: Single;              // Таймер эффекта смерти
    FIsDying: Boolean;               // Находится ли корабль в процессе смерти
    FExplosionEffect: TExplosionEffect;  // Эффект взрыва

    FEngineIndex: Integer;           // Свет двигателя
    FShipRaiting: TShipRaiting;

    // Система стрельбы
    FShootCooldown: Single;
    FShootTimer: Single;
    FLastShotTime: Single;
    FImpacts: array[0..MAX_IMPACTS-1] of TLaserImpact;  // Пул эффектов
    Alpha: Single;

    // Система перегрева лазера
    FLaserHeat: Single;              // Текущий уровень нагрева (0-100)
    FIsOverheated: Boolean;          // Флаг перегрева

    // Система буста
    FBoostActive: Boolean;
    FBaseMaxSpeed: Single;

    // Нагрев обшивки при входе в атмосферу
    FAtmoHeat: Single;              // Текущий нагрев (0.0 - 1.0)
    FAtmoTimer: Single;             // Таймер — сбрасывается при коллизии
    FSavedAlbedo: array of TColorB; // Оригинальные цвета материалов

    function CanShoot: Boolean;
    procedure SetLaserColor(AValue: TColorB);

    function GetFreeImpact: TLaserImpact;  // Получить свободный эффект

    procedure UpdateShield(const DeltaTime: Single);
    procedure UpdateDeathEffect(const DeltaTime: Single);  // Обновление эффекта смерти
    procedure SpawnDeathExplosion;  // Спавн взрыва при смерти
    procedure UpdateAtmoHeat(DeltaTime: Single);




  public
    constructor Create(const AParent: TSpaceEngine; ShipClass_: TShipClass); reintroduce;
    destructor Destroy; override;
    procedure OnCollision(const Actor: TSpaceActor); override;
    procedure Update(const DeltaTime: Single); override;
    procedure Render; override;
    procedure Shoot; virtual;
    procedure HandleShooting(const DeltaTime: Single);
    procedure SpawnImpact(const PositionImpact, Normal: TVector3; ImpactColor: TColorB;
      ABrightness: Single = 10.0; ASpeedMult: Single = 1.0; ASizeMult: Single = 1.0);
    function  ApplyDamage(DamageAmount: Single; DamageSource: TSpaceActor): Boolean;
    procedure SetShieldActive(Active: Boolean);
    procedure RepairShield(Amount: Single);
    procedure RepairHull(Amount: Single);
    procedure UpdateLaserHeat(const DeltaTime: Single);
    function GetLaserHeatPercent: Single;
    // Методы для управления смертью
    procedure Kill; virtual;          // Уничтожить корабль с эффектом
    procedure Revive; virtual;        // Воскресить корабль

    procedure ActivateBoost;
    procedure DeactivateBoost;
    procedure UpdateBoost(DeltaTime: Single);
    procedure SetInAtmosphere(AValue: Boolean);

    function IsAlive: Boolean;
    function GetShieldPercent: Single;
    function GetHullPercent: Single;
    function IsLaserOverheated: Boolean;
    property ShipClass: TShipClass read FShipClass;
    property LaserClass: TShipLaserClass read FLaserClass write FLaserClass;
    property LaserColor: TColorB read FLaserColor write SetLaserColor;
    property ShieldHealth: Single read FShieldHealth;
    property MaxShield: Single read FMaxShield;
    property MaxHull: Single read FMaxHull;
    property HullHealth: Single read FHullHealth write FHullHealth;
    property ShieldActive: Boolean read FShieldActive;
    property IsDying: Boolean read FIsDying;
    property ExplosionEffect: TExplosionEffect read FExplosionEffect write FExplosionEffect;  // Эффект взрыва
    property EnergyTrail: Single read FEnergyTrail write FEnergyTrail;
    property EngineIndex: Integer read FEngineIndex write FEngineIndex;
    property BoostActive: Boolean read FBoostActive;
    property ShipRaiting: TShipRaiting read FShipRaiting write FShipRaiting;
    property ShootTimer: Single read FShootTimer write FShootTimer;
  end;

  { TPlayerShip }
  TPlayerShip = class(TSpaceShip)
  private
    FEnableLight: Boolean;
    FPrevWasMoving: Boolean;
    FIsMoving: Boolean;
    FCurrentSoundLaser, FCurrentSoundHit: Integer;
    FSearchlight: TR3D_Light;
    FEnergyLowPlayed, FOverheatSoundPlayed: Boolean;
    FMissileManagerObj: TObject;
    FTargetEntity: TSpaceActor;
    FMissileFiredCooldown: Single;
    procedure SetEnableLight(AValue: Boolean);
    procedure Shoot; override;
    function GetEnableLight: Boolean;
    procedure SetupLight;

  public
    constructor Create(const AParent: TSpaceEngine; ShipClass_: TShipClass); reintroduce;
    destructor Destroy; override;
    procedure OnCollision(const Actor: TSpaceActor); override;
    procedure Update(const DeltaTime: Single); override;
    procedure UpdateEngineSounds;
    procedure DrawUI;

    procedure FireMissile;
    procedure SelectNextMissile;
    procedure SelectPrevMissile;
    procedure ArmMissile;
    procedure DisarmMissile;
    procedure LockTarget(ATarget: TSpaceActor);
    procedure ClearTarget;

    property Searchlight: TR3D_Light read FSearchlight;
    property EnableLight: Boolean read GetEnableLight write SetEnableLight;
    property MissileManager: TObject read FMissileManagerObj;
    property TargetEntity: TSpaceActor read FTargetEntity write FTargetEntity;
  end;

implementation

uses uLaser, uStation, uPlanet, uMissle; // Добавляем для использования TLaser

{ TExplosionEffect }
function RandomRange(const AMin, AMax: Single): Single;
begin
  Result := AMin + Random * (AMax - AMin);
end;

constructor TExplosionEffect.Create(const APosition: TVector3; Color: TColorB;
  RangePoints: Single);
var
  i, j: Integer;
  WhiteHot, OrangeCore, OrangeMid, DarkRed, Ember: TColorB;
begin
  inherited Create;
  FPosition := APosition;
  FActive := True;
  FLifeTime := 2.0;

  WhiteHot := ColorCreate(255, 255, 255, 255);
  OrangeCore := ColorCreate(255, 200, 80, 255);
  OrangeMid := ColorCreate(255, 130, 30, 255);
  DarkRed := ColorCreate(180, 40, 10, 255);
  Ember := ColorCreate(120, 30, 5, 255);

  // Взрыв 1 — белая вспышка в центре (яркая, быстрая)
  FImpacts[0] := TLaserImpact.Create(0.08, False);
  FImpacts[0].UseFullSphere := True;
  FImpacts[0].SpeedMultiplier := 0.3;
  FImpacts[0].Brightness := 25.0;
  FImpacts[0].ParticleColor := WhiteHot;
  FImpacts[0].Spawn(FPosition, 60);

  // Взрыв 2 — оранжевое ядро (основной объём)
  FImpacts[1] := TLaserImpact.Create(0.15, False);
  FImpacts[1].UseFullSphere := True;
  FImpacts[1].SpeedMultiplier := 0.2;
  FImpacts[1].Brightness := 18.0;
  FImpacts[1].ParticleColor := OrangeCore;
  FImpacts[1].Spawn(FPosition, 80);

  // Взрыв 3 — оранжевые искры
  FImpacts[2] := TLaserImpact.Create(0.1, False);
  FImpacts[2].UseFullSphere := True;
  FImpacts[2].SpeedMultiplier := 0.35;
  FImpacts[2].Brightness := 12.0;
  FImpacts[2].ParticleColor := OrangeMid;
  FImpacts[2].Spawn(FPosition, 50);

  // Взрыв 4 — тёмные обломки
  FImpacts[3] := TLaserImpact.Create(0.2, False);
  FImpacts[3].UseFullSphere := True;
  FImpacts[3].SpeedMultiplier := 0.12;
  FImpacts[3].Brightness := 6.0;
  FImpacts[3].ParticleColor := DarkRed;
  FImpacts[3].Spawn(FPosition, 30);

  // Взрыв 5 — тлеющие угли (медленные, мелкие)
  FImpacts[4] := TLaserImpact.Create(0.06, True);
  FImpacts[4].UseFullSphere := False;
  FImpacts[4].SpeedMultiplier := 0.08;
  FImpacts[4].Brightness := 8.0;
  FImpacts[4].ParticleColor := Ember;
  FImpacts[4].Spawn(FPosition, 40);

  // Взрыв 6..10 — случайные вспышки вокруг эпицентра
  for j := 5 to 10 do
  begin
    FImpacts[j] := TLaserImpact.Create(0.07, False);
    FImpacts[j].UseFullSphere := True;
    FImpacts[j].SpeedMultiplier := 0.25 + Random * 0.2;
    FImpacts[j].Brightness := 10.0 + Random * 10.0;

    case Random(3) of
      0: FImpacts[j].ParticleColor := WhiteHot;
      1: FImpacts[j].ParticleColor := OrangeCore;
      2: FImpacts[j].ParticleColor := OrangeMid;
    end;

    FImpacts[j].Spawn(
      Vector3Add(FPosition, Vector3Create(
        RandomRange(-0.3, 0.3),
        RandomRange(-0.3, 0.3),
        RandomRange(-0.3, 0.3))),
      20 + Random(20));
  end;
end;

destructor TExplosionEffect.Destroy;
var
  i: Integer;
begin
  for i := 0 to 10 do
    if FImpacts[i] <> nil then
      FImpacts[i].Free;
  inherited Destroy;
end;

procedure TExplosionEffect.Update(const DeltaTime: Single);
var
  i: Integer;
begin
  if not FActive then Exit;

  FLifeTime := FLifeTime - DeltaTime;

  for i := 0 to 10 do
    if FImpacts[i] <> nil then
      FImpacts[i].Update(DeltaTime);

  if FLifeTime <= 0 then
    FActive := False;
end;

procedure TExplosionEffect.Draw;
var
  i: Integer;
begin
  if not FActive then Exit;

  for i := 0 to 10 do
    if FImpacts[i] <> nil then
      FImpacts[i].Draw();
end;

function TExplosionEffect.IsAlive: Boolean;
begin
  Result := FActive;
end;

{ TSpaceShip }

function TSpaceShip.CanShoot: Boolean;
begin
  Result := (FShootTimer <= 0) and (not IsDead) and (not FIsDying);
end;

procedure TSpaceShip.SetLaserColor(AValue: TColorB);
begin
  if FLaserColor = AValue then Exit;
  FLaserColor := AValue;
end;

procedure TSpaceShip.Shoot;
var
  Laser: TLaser;
  ShootPos, ForwardDir: TVector3;
  Damage, HeatPerShot, FireRate, HeatFactor, CurrentDelay: Single;
begin
  if (FIsDying) or (FHullHealth < 0.1) then Exit;

  // Параметры лазера по типу (как в oolite)
  case LaserClass of
    lcPulse:    begin Damage := 25.0;  HeatPerShot := 12.0;  FireRate := 0.75; end;
    lcBeam:     begin Damage := 10.0;  HeatPerShot := 6.0;   FireRate := 0.35; end;
    lcBeamSpecial: begin Damage := 22.0;  HeatPerShot := 6.0;   FireRate := 0.40; end;  // to-do
    lcMining:   begin Damage := 80.0;  HeatPerShot := 16.0;  FireRate := 3.50; end;
    lcMilitary: begin Damage := 20.0;  HeatPerShot := 8.0;   FireRate := 0.35; end;
  end;

  // Задержка от нагрева: при нагреве > 50% стрельба замедляется
  if FLaserHeat > 50 then
  begin
    HeatFactor := (FLaserHeat - 50) / 50;
    CurrentDelay := FireRate * (1.0 + HeatFactor * 2.5);
  end
  else
    CurrentDelay := FireRate;

  FShootTimer := CurrentDelay;

  // Добавляем тепло
  FLaserHeat := FLaserHeat + HeatPerShot;
  if FLaserHeat > LASER_MAX_HEAT then
    FLaserHeat := LASER_MAX_HEAT;

  // Выстрел
  ForwardDir := GetForward();
  ShootPos := Vector3Add(Position, Vector3Scale(ForwardDir, CapsuleHeight + 0.5));

  Laser := TLaser.Create(Engine, loPlayer, ShootPos, ForwardDir);
  Laser.Damage := Damage;
  Laser.LaserColor := FLaserColor;
  FLastShotTime := GetTime();
  Laser.Shooter := Self;
  Laser.ParentActor := Self;
end;

function TSpaceShip.GetFreeImpact: TLaserImpact;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to MAX_IMPACTS - 1 do
  begin
    // Ищем неактивный эффект (который уже закончился)
    if not FImpacts[i].Active then
    begin
      Result := FImpacts[i];
      Exit;
    end;
  end;
  // Если все активны - перезаписываем самый старый (первый)
  Result := FImpacts[0];
end;

procedure TSpaceShip.UpdateShield(const DeltaTime: Single);
begin
  if IsDead or FIsDying then Exit;
  // Обновляем таймер восстановления
  if FShieldRechargeTimer > 0 then
  begin
    FShieldRechargeTimer := FShieldRechargeTimer - DeltaTime;
  end;

  // Восстанавливаем щит
  if (FShieldHealth < FMaxShield) and (FShieldRechargeTimer <= 0) then
  begin
    FShieldHealth := FShieldHealth + (FShieldRechargeRate * DeltaTime);

    if FShieldHealth >= FMaxShield then
    begin
      FShieldHealth := FMaxShield;
      FShieldActive := True;
      FShieldColor := SHIELD_COLOR_ACTIVE;
    end
    else if FShieldHealth > 0 then
    begin
      FShieldActive := True;
      // Обновляем цвет при восстановлении
      FShieldColor := ColorLerp(SHIELD_COLOR_DEPLETED, SHIELD_COLOR_ACTIVE,
                                 FShieldHealth / FMaxShield);
    end;
  end;
end;

procedure TSpaceShip.UpdateDeathEffect(const DeltaTime: Single);
var
  DeathProgress: Single;

  EmissionIntensity: Single;
  PulseFactor: Single;
  i: Integer;
begin
  if not FIsDying then Exit;

  // Обновляем таймер смерти
  FDeathTimer := FDeathTimer - DeltaTime;

  // Вычисляем прогресс смерти (0 = только что умер, 1 = полностью мертв)
  DeathProgress := 1.0 - (FDeathTimer / DEATH_FADE_DURATION);
  DeathProgress := Clamp(DeathProgress, 0.0, 1.0);

  if FDeathTimer > 0 then
  begin
    // Продолжаем движение по инерции
    inherited Update(DeltaTime);



    // Постепенно уменьшаем прозрачность (эффект исчезновения)
    Alpha := 1.0 - DeathProgress * 0.8;  // Не полностью прозрачный, чтобы был виден красный цвет

    // Эффект пульсации для яркости
    PulseFactor := 0.5 + 0.5 * Sin(GetTime() * 20.0); // Быстрая пульсация

    // Интенсивность свечения - чем ближе к смерти, тем ярче
    EmissionIntensity := 5.0 + (DeathProgress * 15.0) + (PulseFactor * 8.0);

    // Визуальные эффекты - все материалы становятся ярко-красными
    if (Model.materialCount > 0) then
    begin
      try
        // Делаем все материалы ярко-красными
        for i := 0 to Model.materialCount -1 do
        begin
          Model.materials[i].emission.color := TrailColor;
          Model.materials[i].emission.energy := EmissionIntensity;

          // Также меняем альбедо на красный для большей яркости
          Model.materials[i].albedo.color := ColorLerp(
            ColorCreate(255, 255, 255, 255),
            TrailColor,
            DeathProgress
          );
        end;

        // Дополнительный эффект - если есть двигатель, делаем его еще ярче
        if (FEngineIndex >= 0) and (FEngineIndex < Model.materialCount) then
        begin
          Model.materials[FEngineIndex].emission.energy := EmissionIntensity * 2.0;
          Model.materials[FEngineIndex].emission.color := TrailColor;
        end;
      except
        // Игнорируем ошибки при работе с материалами
      end;
    end;

    // Отключаем коллизию при сильном повреждении
    if DeathProgress > 0.7 then
      DoCollision := False;
  end
  else
  begin
    // Анимация смерти завершена - корабль полностью уничтожен
    FIsDying := False;

    // Скрываем корабль
    Visible := False;
    DoCollision := False;

    // Сбрасываем параметры
    Alpha := 1.0;

    // Создаем эффект взрыва
    SpawnDeathExplosion;
  end;
end;

procedure TSpaceShip.SpawnDeathExplosion;
begin
  // Создаем отдельный объект взрыва
  if FExplosionEffect = nil then
    FExplosionEffect := TExplosionEffect.Create(Position, TrailColor);
end;

function TSpaceShip.GetLaserHeatPercent: Single;
begin
  Result := FLaserHeat / LASER_MAX_HEAT;
end;

function TSpaceShip.ApplyDamage(DamageAmount: Single; DamageSource: TSpaceActor): Boolean;
var
  DamageToHull: Single;
  DamageToShield: Single;
begin
  Result := False;

  if IsDead or FIsDying then Exit;

  // Применяем урон к щиту
  if FShieldActive and (FShieldHealth > 0) then
  begin
    // Щит поглощает часть урона
    DamageToShield := DamageAmount * SHIELD_DAMAGE_REDUCTION;
    DamageToHull := DamageAmount * (1 - SHIELD_DAMAGE_REDUCTION);

    // Уменьшаем щит
    FShieldHealth := FShieldHealth - DamageToShield;

    if FShieldHealth < 0 then
    begin
      // Щит полностью разрядился, остаток урона идет в корпус
      DamageToHull := DamageToHull + Abs(FShieldHealth);
      FShieldHealth := 0;
      FShieldActive := False;
      FShieldColor := SHIELD_COLOR_DEPLETED;
    end;

    // Применяем урон к корпусу
    FHullHealth := FHullHealth - DamageToHull;
  end
  else
  begin
    // Нет щита - весь урон в корпус
    FHullHealth := FHullHealth - DamageAmount;
  end;

  // Сбрасываем таймер восстановления щита
  FShieldRechargeTimer := SHIELD_RECHARGE_DELAY;

  // Проверяем смерть
  if FHullHealth <= 0 then
  begin
    FHullHealth := 0;

    if (DamageSource is TLaser) then
    begin
      if (DamageSource as TLaser).Shooter is TPlayerShip then
        Universe.AddKill;
    end
    else if (DamageSource is TMissile) then
    begin
      if (DamageSource as TMissile).ParentActor is TPlayerShip then
        Universe.AddKill;
    end;

    Kill;
    Result := True;
  end;

  // Визуальная обратная связь при получении урона
  if FShieldHealth > 0 then
  begin
    FShieldColor := ColorLerp(SHIELD_COLOR_DEPLETED, SHIELD_COLOR_ACTIVE,
                              FShieldHealth / FMaxShield);
  end;
end;

procedure TSpaceShip.Kill;
begin
  if IsDead or FIsDying then Exit;

  // Устанавливаем состояние умирания
  FIsDying := True;
  FDeathTimer := DEATH_FADE_DURATION;

  // Отключаем управление
  DoCollision := False;
end;

procedure TSpaceShip.Revive;
begin
  if not IsDead and not FIsDying then Exit;

  // Сбрасываем здоровье
  FHullHealth := FMaxHull;
  FShieldHealth := FMaxShield;
  FShieldActive := True;
  FShieldColor := SHIELD_COLOR_ACTIVE;
  FShieldRechargeTimer := 0;

  // Сбрасываем состояние смерти
  FIsDying := False;
  FDeathTimer := 0;
  // IsDead := False;

  // Включаем видимость и коллизию
  Visible := True;
  DoCollision := True;

  // Сбрасываем параметры
  Alpha := 1.0;
  //Scale := 1.0;

  // Удаляем эффект взрыва если он есть
  if FExplosionEffect <> nil then
    FreeAndNil(FExplosionEffect);
end;

procedure TSpaceShip.RepairHull(Amount: Single);
begin
  FHullHealth := Min(FHullHealth + Amount, FMaxHull);
  if (FHullHealth > 0) and IsDead then
  begin
    Revive;
  end;
end;

procedure TSpaceShip.UpdateLaserHeat(const DeltaTime: Single);
begin
  // Только обычное охлаждение, никаких штрафов и сбросов
  if FLaserHeat > 0 then
  begin
    FLaserHeat := FLaserHeat - (LASER_COOLDOWN_RATE * DeltaTime);
    if FLaserHeat < 0 then
      FLaserHeat := 0;
  end;
end;

procedure TSpaceShip.UpdateAtmoHeat(DeltaTime: Single);
var
  heatColor: TColorB;
  emR, emG, emB: Single;
  i: Integer;
begin
  // Обновляем таймер атмосферы
  if FAtmoTimer > 0 then
    FAtmoTimer := FAtmoTimer - DeltaTime;

  // Нагрев при коллизии, охлаждение при выходе
  if FAtmoTimer > 0 then
    FAtmoHeat := Min(FAtmoHeat + 0.5 * DeltaTime, 1.0)
  else
    FAtmoHeat := Max(FAtmoHeat - 0.8 * DeltaTime, 0.0);

  if FAtmoHeat < 0.01 then
  begin
    // Полностью восстанавливаем оригинальные цвета (кроме двигателя)
    if (Model.materialCount > 0) and (Length(FSavedAlbedo) = Model.materialCount) then
    begin
      for i := 0 to Model.materialCount - 1 do
      begin
        if i = FEngineIndex then Continue;
        Model.materials[i].emission.energy := 0;
        Model.materials[i].albedo.color := FSavedAlbedo[i];
      end;
    end;
    Exit;
  end;
  if Model.materialCount = 0 then Exit;

  // Цвет нагрева: от оранжевого к белому (без пульсации)
  emR := Clamp(200 + 55 * FAtmoHeat, 200, 255);
  emG := Clamp(100 + 80 * FAtmoHeat, 80, 200);
  emB := Clamp(20 + 60 * FAtmoHeat, 10, 80);
  heatColor := ColorCreate(Round(emR), Round(emG), Round(emB), 255);

  for i := 0 to Model.materialCount - 1 do
  begin
    if i = FEngineIndex then Continue;
    // Плавное свечение обшивки
    Model.materials[i].emission.color := heatColor;
    Model.materials[i].emission.energy := FAtmoHeat * 4.0;

    // Альбедо смещается к оранжевому
    if i < Length(FSavedAlbedo) then
      Model.materials[i].albedo.color := ColorLerp(FSavedAlbedo[i], heatColor, FAtmoHeat * 0.3);
  end;
end;

constructor TSpaceShip.Create(const AParent: TSpaceEngine; ShipClass_: TShipClass);
var
  i: integer;

begin
  inherited Create(AParent);

  // Устанавливаем класс корабля
  FShipClass := ShipClass_;
  FShipRaiting := Harmless;
  FEnergyTrail := 60.0;

  // Инициализация переменных смерти
  FDeathTimer := 0;
  FIsDying := False;
  FExplosionEffect := nil;
  Visible := True;

  FLaserColor := GREEN;

  // Загружаем модель корабля
  case ShipClass_ of
    scCobraMk3:
    begin
      LoadModelFromFile('data/models/ships/cobra_mk3.glb');
      CapsuleHeight := 0.3;
      CapsuleRadius := 0.3;
      FEngineIndex := 2;
      MaxSpeed := 35;
      FMaxShield := 160;
      FMaxHull := 256;
      FShieldRechargeRate := 4.0;
    end;

    scAspMk2:
    begin
      LoadModelFromFile('data/models/ships/asp_mk2.glb');
      CapsuleHeight := 0.3;
      CapsuleRadius := 0.2;
      FEngineIndex := 2;
      MaxSpeed := 40;
      FMaxShield := 192;
      FMaxHull := 350;
      FShieldRechargeRate := 4.0;
    end;

    scFerdelance:
    begin
      LoadModelFromFile('data/models/ships/ferdelance.glb');
      CapsuleHeight := 0.6;
      CapsuleRadius := 0.2;
      FEngineIndex := 0;
      MaxSpeed := 30;
      FMaxShield := 192;
      FMaxHull := 150;
      FShieldRechargeRate := 4.5;
    end;

    scKrait:
    begin
      LoadModelFromFile('data/models/ships/krait.glb');
      CapsuleHeight := 1.6;
      CapsuleRadius := 0.6;
      FEngineIndex := 0;
      MaxSpeed := 30;
      FMaxShield := 192;
      FMaxHull := 250;
      FShieldRechargeRate := 2.5;
    end;

    scPython:
    begin
      LoadModelFromFile('data/models/ships/python.glb');
      CapsuleHeight := 0.8;
      CapsuleRadius := 0.3;
      FEngineIndex := 1;
      MaxSpeed := 20;
      FMaxShield := 224;
      FMaxHull := 450;
      FShieldRechargeRate := 2.5;
    end;

    scViper:
    begin
      LoadModelFromFile('data/models/ships/viper.glb');
      CapsuleHeight := 0.2;
      CapsuleRadius := 0.2;
      FEngineIndex := 1;
      MaxSpeed := 32;
      LaserClass := lcBeamSpecial;
      FMaxShield := 128;
      FMaxHull := 180;
      FShieldRechargeRate := 4.0;
    end;

    scMissle:
    begin
      LoadModelFromFile('data/models/ships/missle.glb');
      CapsuleHeight := 0.2;
      CapsuleRadius := 0.2;
      FEngineIndex := 0;
      MaxSpeed := 32;
    end;
  end;

  // Инициализация щита и повреждений (после установки FMaxShield)
  FShieldHealth := FMaxShield;
  FHullHealth := FMaxHull;
  FShieldRechargeTimer := 0;
  FShieldActive := True;
  FShieldColor := SHIELD_COLOR_ACTIVE;

  // Настройки физики и движения
  //Scale := 1;
  Alpha := 1.0;
  ColliderType := ctCapsule;
  DoCollision := True;
  AlignToHorizon := False;


  // Инициализация системы стрельбы
  FShootCooldown := 0.25;
  FShootTimer := 0;
  FLastShotTime := 0;
  FLaserClass := lcMining;

  // Инициализация системы перегрева
  FLaserHeat := 0;
  FIsOverheated := False;


  // Настройка материалов модели после загрузки

  try


    if (Model.materialCount > 0) and (FEngineIndex >= 0) and
       (FEngineIndex < Model.materialCount) then
    begin
      // Настройка материалов двигателя
      Model.materials[FEngineIndex].emission.color := TrailColor;
      Model.materials[FEngineIndex].emission.energy := 0;

      // Настройка ORM параметров для всех материалов
      {
      for i := 0 to Model^.materialCount - 1 do
      begin
        // Можно настроить металличность, шероховатость и т.д.
        Model^.materials[i].orm.occlusion := MAT_OCCLUSION;
        Model^.materials[i].orm.roughness := MAT_ROUGHESS;
        Model^.materials[i].orm.metalness := MAT_MEATALNESS;
      end;
      }
    end;
  except
    // Игнорируем ошибки при настройке материалов
  end;

  // Сохраняем оригинальные цвета материалов для эффекта нагрева
  if Model.materialCount > 0 then
  begin
    SetLength(FSavedAlbedo, Model.materialCount);
    for i := 0 to Model.materialCount - 1 do
      FSavedAlbedo[i] := Model.materials[i].albedo.color;
  end;

  // Создаем пул эффектов
  for i := 0 to MAX_IMPACTS - 1 do
  begin
    //FImpacts[i] := TLaserImpact.CreateFromFile('data/textures/gfx/Explosion.png', 0.05, False);
    FImpacts[i] := TLaserImpact.Create(0.05, False);
    FImpacts[i].UseFullSphere := True;
    FImpacts[i].SpeedMultiplier := 0.05;
    FImpacts[i].ParticleColor := WHITE;
  end;

  // Визуальный щит-барьер — УДАЛЁН (используем плазму перед кораблём)
  FAtmoHeat := 0.0;
  FAtmoTimer := 0.0;
end;

destructor TSpaceShip.Destroy;
var
  i: Integer;
begin
  FreeAndNil(FExplosionEffect);
  for i := 0 to MAX_IMPACTS - 1 do
    FreeAndNil(FImpacts[i]);
  inherited Destroy;
end;

procedure TSpaceShip.OnCollision(const Actor: TSpaceActor);
var
  Impact: TLaserImpact;
  DamageAmount: Single;
begin
  inherited OnCollision(Actor);
  if (Actor = Self) then exit;

  // Не обрабатываем коллизии если умираем
  if FIsDying then Exit;

  // Обработка урона от лазера
  if Actor is TLaser then
  begin
    DamageAmount := (Actor as TLaser).Damage;
    ApplyDamage(DamageAmount, Actor);
    Exit;
  end
  // Столкновение с другим кораблем
  else
    if Actor is TMissile then
  begin
    Impact := GetFreeImpact;
    if Impact <> nil then
    begin
      Impact.Spawn(Actor.Position, 100);
      Impact.ParticleColor := RED;
    end;
    Exit;
  end
  else

  if (Actor is TSpaceShip) then
  begin
    DamageAmount := GetSpeed() * 0.5;
    ApplyDamage(DamageAmount, Actor);

    Impact := GetFreeImpact;
    if Impact <> nil then
    begin
      Impact.Spawn(Actor.Position, 4);
      Impact.ParticleColor := WHITE;
    end;
    Exit;
  end;
  {
  else if (Actor is TSpaceStation) then
  begin
    DamageAmount := GetSpeed() * 50;
    ApplyDamage(DamageAmount, Actor);
  end;
  }
end;

procedure TSpaceShip.HandleShooting(const DeltaTime: Single);
begin
  if FIsDying then Exit;

  if FShootTimer > 0 then
    FShootTimer := FShootTimer - DeltaTime;

  if CanShoot then
    Shoot;
end;

procedure TSpaceShip.SpawnImpact(const PositionImpact, Normal: TVector3;
  ImpactColor: TColorB; ABrightness: Single; ASpeedMult: Single; ASizeMult: Single);
var
  Impact: TLaserImpact;
begin
  Impact := GetFreeImpact;
  if Impact <> nil then
  begin
    Impact.SpawnWithNormal(PositionImpact, Normal, 40);
    Impact.ParticleColor := ImpactColor;
    Impact.Brightness := ABrightness;
    Impact.SpeedMultiplier := ASpeedMult;
    Impact.SizeMultiplier := ASizeMult;
  end;
end;

procedure TSpaceShip.SetShieldActive(Active: Boolean);
begin
  FShieldActive := Active;
  if not Active then
    FShieldColor := SHIELD_COLOR_DEPLETED
  else if FShieldHealth > 0 then
    FShieldColor := ColorLerp(SHIELD_COLOR_DEPLETED, SHIELD_COLOR_ACTIVE,
                              FShieldHealth / FMaxShield);
end;

procedure TSpaceShip.RepairShield(Amount: Single);
begin
  FShieldHealth := Min(FShieldHealth + Amount, FMaxShield);
  if FShieldHealth > 0 then
  begin
    FShieldActive := True;
    FShieldColor := ColorLerp(SHIELD_COLOR_DEPLETED, SHIELD_COLOR_ACTIVE,
                              FShieldHealth / FMaxShield);
  end;
end;

function TSpaceShip.IsAlive: Boolean;
begin
  Result := (not IsDead) and (not FIsDying);
end;

function TSpaceShip.GetShieldPercent: Single;
begin
  Result := FShieldHealth / FMaxShield;
end;

function TSpaceShip.GetHullPercent: Single;
begin
  Result := FHullHealth / FMaxHull;
end;

function TSpaceShip.IsLaserOverheated: Boolean;
begin
  if FLaserHeat >= LASER_MAX_HEAT then
    FIsOverheated := True
  else if FLaserHeat < LASER_MAX_HEAT * 0.3 then
    FIsOverheated := False;
  Result := FIsOverheated;
end;

procedure TSpaceShip.SetInAtmosphere(AValue: Boolean);
begin
  if AValue then
    FAtmoTimer := 0.5  // Сбрасываем таймер при коллизии
  else
    FAtmoTimer := 0;
end;

procedure TSpaceShip.Update(const DeltaTime: Single);
var i: integer;

begin
  // Обновляем эффект взрыва если он существует
  if FExplosionEffect <> nil then
  begin
    FExplosionEffect.Update(DeltaTime);
    if not FExplosionEffect.IsAlive then
    begin
      FreeAndNil(FExplosionEffect);
      Dead;
    end;
  end;

  // Если умираем, обрабатываем эффект смерти
  if FIsDying then
  begin
    UpdateDeathEffect(DeltaTime);
    for i := 0 to MAX_IMPACTS - 1 do
      FImpacts[i].Update(DeltaTime);
    Exit;
  end;

  // Если мертв - не обновляем
  if IsDead then Exit;

  // Обычное обновление для живых кораблей
  inherited Update(DeltaTime);

  // Визуальные эффекты двигателя
  if (Model.materialCount > 0) and (FEngineIndex >= 0) then
  begin
    Model.materials[FEngineIndex].emission.color := TrailColor;
    if FBoostActive then
      Model.materials[FEngineIndex].emission.energy := Clamp(Abs(Self.GetSpeed)/FBaseMaxSpeed * FEnergyTrail * 1.15, 0.1, FEnergyTrail * 1.15)
    else
      Model.materials[FEngineIndex].emission.energy := Clamp(Abs(Self.GetSpeed)/MaxSpeed * FEnergyTrail, 0.1, FEnergyTrail);
  end;

  // Обновляем буст (проверка расстояния до объектов)
  UpdateBoost(DeltaTime);

  // Обновляем щит
  UpdateShield(DeltaTime);

  // Обновляем нагрев обшивки
  UpdateAtmoHeat(DeltaTime);

  // Обновляем перегрев лазера
  UpdateLaserHeat(DeltaTime);

  // Обновляем все активные эффекты
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Update(DeltaTime);
end;

procedure TSpaceShip.Render;
var
  i: integer;
begin
  // Рендерим эффект взрыва если он есть
  if FExplosionEffect <> nil then
    FExplosionEffect.Draw;

  // Не рендерим мертвый корабль
  if IsDead then Exit;

  inherited Render;

  // Рендерим все активные эффекты
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Draw();
end;

{ TPlayerShip }

procedure TPlayerShip.Shoot;
begin
  inherited Shoot;
  SetSoundVolume(LaserSound[FCurrentSoundLaser], FXSoundVolume / 2);
  PlaySound(LaserSound[FCurrentSoundLaser]);
  Inc(FCurrentSoundLaser);
  if (FCurrentSoundLaser >= MAX_LASER_SOUND - 1) then
    FCurrentSoundLaser := 0;
end;

function TPlayerShip.GetEnableLight: Boolean;
begin
  Result := False;
  if R3D_IsLightValid(FSearchlight) then
  begin
    FEnableLight := R3D_IsLightEnabled(FSearchlight);
    Result := FEnableLight;
  end;
end;

procedure TPlayerShip.SetEnableLight(AValue: Boolean);
begin
  if R3D_IsLightValid(FSearchlight) then
  begin
    if AValue then
      R3D_EnableLight(FSearchlight)
    else
      R3D_DisableLight(FSearchlight);
    FEnableLight := AValue;
  end;
end;

constructor TPlayerShip.Create(const AParent: TSpaceEngine;
  ShipClass_: TShipClass);
begin
  inherited Create(AParent, ShipClass_);

  FPrevWasMoving := False;
  FIsMoving := False;
  EngineAmbient.looping := True;
  FCurrentSoundLaser := 0;
  FCurrentSoundHit := 0;
  FEnergyLowPlayed := False;
  FEnableLight := False;
  FMissileManagerObj := TMissileManager.Create;
  FTargetEntity := nil;
  FMissileFiredCooldown := 0;
  SetupLight;
end;

destructor TPlayerShip.Destroy;
begin
  FMissileManagerObj.Free;
  if R3D_IsLightValid(FSearchlight) then
    R3D_DestroyLight(FSearchlight);
  inherited Destroy;
end;

procedure TPlayerShip.OnCollision(const Actor: TSpaceActor);
begin
  inherited OnCollision(Actor);

  if (Actor is TSpaceActor) and not (Actor is TLaser) and not (Actor is TPLanet) then
  begin
    if GetSpeed() > 0.7 then
    begin
      if not IsSoundPlaying(ShipHit) then
      begin
        SetSoundVolume(ShipHit, FXSoundVolume);
        PlaySound(ShipHit);
      end;
    end;
  end;

  if (Actor is TLaser) then
  begin
    SetSoundVolume(LaserHit, FXSoundVolume);
    PlaySound(LaserHit);
  end;

  if (Actor is TPlanet) then
  begin
    SetSoundVolume(Warning, FXSoundVolume);
    if not IsSoundPlaying(Warning) then  PlaySound(Warning);
  end;


end;

procedure TPlayerShip.Update(const DeltaTime: Single);
begin
  inherited Update(DeltaTime);

  if FSearchlight > 0 then
  begin
    R3D_SetLightDirection(FSearchlight, Self.GetForward);
    R3D_SetLightPosition(FSearchlight, Vector3Add(Position, GetForward(1)));
  end;

  // Update missile cooldown
  if FMissileFiredCooldown > 0 then
    FMissileFiredCooldown := FMissileFiredCooldown - DeltaTime;

  // Sync missile manager with player data
  TMissileManager(FMissileManagerObj).SyncFromPlayer(
    Universe.Player.MissileCount,
    Universe.Player.HardenedMissiles
  );

  // Update missile manager
  TMissileManager(FMissileManagerObj).Update(DeltaTime);

  UpdateEngineSounds;
end;

procedure TPlayerShip.SetupLight;
begin
  if FSearchlight = 0 then
  begin
    FSearchlight := R3D_CreateLight(R3D_LIGHT_SPOT);
    R3D_DisableLight(FSearchlight);  // вместо R3D_SetLightActive(..., False)
    R3D_SetLightColor(FSearchlight, WHITE);
    R3D_SetLightRange(FSearchlight, 20.0);
    R3D_SetLightAngle(FSearchlight, 20.0, 40.0);  // объединенная функция для обоих углов
  end;
end;

procedure TPlayerShip.DrawUI;
var
  BarX, BarY: Integer;
  FontSize: Integer;
  CurrentSpeed: Single;
  TextStr: string;
  TextPos: TVector2;
  TextSize: TVector2;
  Bars: THudBars;
  Mgr: TMissileManager;
  MissileY: Integer;
  MissileColor: TColorB;
  I: Integer;
  TargetDist: Single;
begin
  FontSize := 10;
  CurrentSpeed := GetSpeed() * 5;

  BarX := UI_BAR_PADDING;
  BarY := GetScreenHeight() - (UI_BAR_HEIGHT + UI_BAR_GAP) * 4 - UI_BAR_PADDING;

  Bars := THudBars.Create;
  try
    Bars.DrawShieldBar(BarX, BarY, FShieldHealth, FMaxShield);

    TextStr := Format('SHIELD: %.0f/%.0f', [FShieldHealth, FMaxShield]);
    TextSize := MeasureTextEx(GetFontDefault, PChar(TextStr), FontSize, 1);
    TextPos := Vector2Create(BarX + 22, BarY + (UI_BAR_HEIGHT - TextSize.y) / 2);
    DrawTextEx(GetFontDefault, PChar(TextStr), TextPos, FontSize, 1, WHITE);
    GuiDrawIcon(202,Trunc(TextPos.x - 18),Trunc(TextPos.y - 3 ), 1, WHITE);

    Bars.DrawHullBar(BarX, BarY + UI_BAR_HEIGHT + UI_BAR_GAP, FHullHealth, FMaxHull);

    TextStr := Format('HULL: %.0f/%.0f', [FHullHealth, FMaxHull]);
    TextSize := MeasureTextEx(GetFontDefault, PChar(TextStr), FontSize, 1);
    TextPos := Vector2Create(BarX + 22, BarY + UI_BAR_HEIGHT + UI_BAR_GAP + (UI_BAR_HEIGHT - TextSize.y) / 2);  // barx+10
    DrawTextEx(GetFontDefault, PChar(TextStr), TextPos, FontSize, 1, WHITE);
    GuiDrawIcon(186,Trunc(TextPos.x - 18),Trunc(TextPos.y - 3), 1, WHITE);

    Bars.DrawSpeedBar(BarX, BarY + (UI_BAR_HEIGHT + UI_BAR_GAP) * 2, CurrentSpeed, MaxSpeed);

    TextStr := Format('SPEED: %.1f / %.0f', [CurrentSpeed, MaxSpeed]);
    TextSize := MeasureTextEx(GetFontDefault, PChar(TextStr), FontSize, 1);
    TextPos := Vector2Create(BarX + 22, BarY + (UI_BAR_HEIGHT + UI_BAR_GAP) * 2 + (UI_BAR_HEIGHT - TextSize.y) / 2);
     DrawTextEx(GetFontDefault, PChar(TextStr), TextPos, FontSize, 1, WHITE);
    GuiDrawIcon(150,Trunc(TextPos.x - 18),Trunc(TextPos.y - 3), 1, WHITE);

    Bars.DrawLaserBar(BarX, BarY + (UI_BAR_HEIGHT + UI_BAR_GAP) * 3, FLaserHeat, LASER_MAX_HEAT);

    if FLaserHeat >= LASER_MAX_HEAT - 5 then
      TextStr := 'OVERHEATED!'
    else
      TextStr := Format('LASER: %.0f/%.0f', [FLaserHeat, LASER_MAX_HEAT]);
    TextSize := MeasureTextEx(GetFontDefault, PChar(TextStr), FontSize, 1);
    TextPos := Vector2Create(BarX + 22, BarY + (UI_BAR_HEIGHT + UI_BAR_GAP) * 3 + (UI_BAR_HEIGHT - TextSize.y) / 2);
    DrawTextEx(GetFontDefault, PChar(TextStr), TextPos, FontSize, 1, WHITE);
    GuiDrawIcon(145,Trunc(TextPos.x - 18),Trunc(TextPos.y - 3), 1, WHITE);
    if not FShieldActive then
    begin
      TextStr := 'SHIELD OFFLINE';
      TextSize := MeasureTextEx(GameFont, PChar(TextStr), FontSize, 1);
      TextPos := Vector2Create(BarX + 22, BarY - TextSize.y - 5);
      DrawTextEx(GetFontDefault, PChar(TextStr), TextPos, FontSize, 1, RED);
    end
    else if FShieldRechargeTimer > 0 then
    begin
      TextStr := Format('RECHARGING: %.1f', [FShieldRechargeTimer]);
      TextSize := MeasureTextEx(GameFont, PChar(TextStr), FontSize, 1);
      TextPos := Vector2Create(BarX + 22, BarY - TextSize.y - 5);
      DrawTextEx(GetFontDefault, PChar(TextStr), TextPos, FontSize, 1, ORANGE);
    end;

    // === MISSILE STATUS (top-left corner) ===
    Mgr := TMissileManager(FMissileManagerObj);
    MissileY := 10;

    case Mgr.GetStatus of
      msSafe:
        TextStr := 'MISSILES: SAFE';
      msArmed:
        TextStr := Format('MISSILES: ARMED [%d/%d]', [Mgr.GetMissileCount, Mgr.PylonCount]);
      msTargetLocked:
        TextStr := Format('MISSILE: LOCKED [%d/%d]', [Mgr.GetMissileCount, Mgr.PylonCount]);
    else
      TextStr := 'MISSILES: NONE';
    end;

    if Mgr.GetMissileCount = 0 then
      MissileColor := DARKGRAY
    else if Mgr.GetStatus = msTargetLocked then
      MissileColor := RED
    else if Mgr.GetStatus = msArmed then
      MissileColor := YELLOW
    else
      MissileColor := WHITE;

    TextSize := MeasureTextEx(GetFontDefault, PChar(TextStr), FontSize, 1);
    TextPos := Vector2Create(10, MissileY);
    DrawTextEx(GetFontDefault, PChar(TextStr), TextPos, FontSize, 1, MissileColor);

    // Draw pylon indicators
    for I := 0 to Mgr.PylonCount - 1 do
    begin
      if I < Mgr.GetMissileCount then
        DrawRectangle(10 + I * 12, MissileY + 14, 8, 8, RED)
      else
        DrawRectangle(10 + I * 12, MissileY + 14, 8, 8, DARKGRAY);
    end;

    // Target info
    if (Mgr.Target <> nil) and not Mgr.Target.IsDead then
    begin
      TargetDist := Vector3Distance(Position, Mgr.Target.Position);
      TextStr := Format('TARGET: %.1f', [TargetDist]);
      TextSize := MeasureTextEx(GetFontDefault, PChar(TextStr), FontSize, 1);
      TextPos := Vector2Create(60, MissileY);
      DrawTextEx(GetFontDefault, PChar(TextStr), TextPos, FontSize, 1, ORANGE);
    end;

  finally
    Bars.Free;
  end;
end;

procedure TPlayerShip.FireMissile;
var
  NewMissile: TMissile;
  ForwardDir: TVector3;
  Mgr: TMissileManager;
begin
  if FMissileFiredCooldown > 0 then Exit;
  Mgr := TMissileManager(FMissileManagerObj);
  if not Mgr.CanFire then Exit;
  if Mgr.Target = nil then Exit;

  ForwardDir := GetForward;
  NewMissile := TMissile.Create(Engine, Position, Mgr.Target, ForwardDir);
  NewMissile.ParentActor := Self;

  if NewMissile <> nil then
  begin
    Engine.Add(NewMissile);
    Mgr.RemoveMissile(Mgr.ActivePylon);
    Universe.UseMissile;
    Mgr.SelectNextPylon;
    FMissileFiredCooldown := 0.5;
  end;
end;

procedure TPlayerShip.SelectNextMissile;
begin
  TMissileManager(FMissileManagerObj).SelectNextPylon;
end;

procedure TPlayerShip.SelectPrevMissile;
begin
  TMissileManager(FMissileManagerObj).SelectPrevPylon;
end;

procedure TPlayerShip.ArmMissile;
begin
  TMissileManager(FMissileManagerObj).ArmMissile;
end;

procedure TPlayerShip.DisarmMissile;
begin
  TMissileManager(FMissileManagerObj).DisarmMissile;
end;

procedure TPlayerShip.LockTarget(ATarget: TSpaceActor);
begin
  TMissileManager(FMissileManagerObj).LockTarget(ATarget);
end;

procedure TPlayerShip.ClearTarget;
begin
  TMissileManager(FMissileManagerObj).ClearTarget;
end;

procedure TPlayerShip.UpdateEngineSounds;
var
  MySpeed: Single;
  SpeedThreshold: Single;
begin
  if FHullHealth < 0.1 then exit;

  // Звук перегрева
  if FIsOverheated and not FOverheatSoundPlayed then
  begin
    PlaySound(LaserOverheat);
    FOverheatSoundPlayed := True;
  end
  else if not FIsOverheated then
    FOverheatSoundPlayed := False;

  // Проигрываем звук низкого здоровья
   if (FHullHealth <= 20) and not FEnergyLowPlayed then
   begin
     PlaySound(EnergyLow);
     FEnergyLowPlayed := True;
   end;

   // Если здоровье выше порога - сбрасываем флаг для следующего захода
   if FHullHealth > 20 then
     FEnergyLowPlayed := False;

  if IsDead or FIsDying then
  begin
    if IsMusicStreamPlaying(EngineAmbient) then
      StopMusicStream(EngineAmbient);
    Exit;
  end;

  MySpeed := GetSpeed();
  SpeedThreshold := 0.1;

  FIsMoving := MySpeed > SpeedThreshold;

  if FIsMoving and not FPrevWasMoving then
  begin
    SetSoundVolume(EngineSound[0], FXSoundVolume);
    PlaySound(EngineSound[0]);

    if not IsMusicStreamPlaying(EngineAmbient) then
    begin
      SetMusicVolume(EngineAmbient, 0.3 + (MySpeed / MaxSpeed) * 0.5);
      PlayMusicStream(EngineAmbient);
    end;
  end
  else if not FIsMoving and FPrevWasMoving then
  begin
    SetSoundVolume(EngineSound[1], FXSoundVolume);
    PlaySound(EngineSound[1]);

    if IsMusicStreamPlaying(EngineAmbient) then
      StopMusicStream(EngineAmbient);
  end;

  if IsMusicStreamPlaying(EngineAmbient) then
  begin
    UpdateMusicStream(EngineAmbient);

    if FIsMoving then
      SetMusicVolume(EngineAmbient, (0.3 + (MySpeed / MaxSpeed) * 0.5) * FXSoundVolume);
  end;

  FPrevWasMoving := FIsMoving;
end;

procedure TSpaceShip.ActivateBoost;
var
  i: Integer;
  NearObject: Boolean;
begin
  if FBoostActive then Exit;

  NearObject := False;
  if Assigned(Engine) then
  begin
    for i := 0 to Engine.Count - 1 do
    begin
      if (Engine.Items[i] <> nil) and (Engine.Items[i] <> Self) and
         not Engine.Items[i].IsDead and
         (Vector3Distance(Position, Engine.Items[i].Position) < 100.0) then
      begin
        NearObject := True;
        Break;
      end;
    end;
  end;

  if NearObject then Exit;

  FBaseMaxSpeed := MaxSpeed;
  MaxSpeed := MaxSpeed * 2;
  FBoostActive := True;
end;

procedure TSpaceShip.DeactivateBoost;
begin
  if not FBoostActive then Exit;
  MaxSpeed := FBaseMaxSpeed;
  FBoostActive := False;
end;

procedure TSpaceShip.UpdateBoost(DeltaTime: Single);
var
  i: Integer;
  NearObject: Boolean;
begin
  if not FBoostActive then Exit;

  NearObject := False;
  if Assigned(Engine) then
  begin
    for i := 0 to Engine.Count - 1 do
    begin
      if (Engine.Items[i] <> nil) and (Engine.Items[i] <> Self) and
         not Engine.Items[i].IsDead and
         not (Engine.Items[i] is TLaser) and
         (Vector3Distance(Position, Engine.Items[i].Position) < 100.0) then
      begin
        NearObject := True;
        Break;
      end;
    end;
  end;

  if NearObject then
    DeactivateBoost;
end;

end.
