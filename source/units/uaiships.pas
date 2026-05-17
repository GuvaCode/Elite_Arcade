unit uAiShips;
{$mode ObjFPC}{$H+}
interface
uses
  RayLib, RayMath, Classes, SysUtils, SpaceEngine, uSpaceShip, DigestMath, Math;
const
  // === СИНХРОНИЗАЦИЯ С ИГРОКОМ ===
  AI_INPUT_STEP      = 0.15;   // Точно как Step в ApplyInputToShip
  // === ПОВЕДЕНИЕ И ДАЛЬНОСТИ ===
  AI_SCAN_RANGE      = 180.0;  // Обнаружение цели
  AI_LOSS_RANGE      = 250.0;  // Потеря цели
  AI_ATTACK_RANGE    = 110.0;  // Дистанция начала атаки
  AI_CLOSE_RANGE     = 35.0;   // Близкая дистанция (фланговый проход)
  // === ИЗБЕГАНИЕ ПРЕПЯТСТВИЙ ===
  AVOID_RADIUS       = 60.0;
  AVOID_CONE_DEG     = 70.0;
  AVOID_STRENGTH     = 2.0;
  // === СТРЕЛЬБА ===
  SHOOT_ALIGN_ELITE  = 8.0;
  SHOOT_ALIGN_NOOB   = 25.0;
type
  TAiState = (asPatrol, asAttack);  // Убран asReturn — ИИ не сбегает лечиться
  TVector3Array = array of TVector3;
  { TAiShip - Реалистичный космический ИИ с перегревом }
  TAiShip = class(TSpaceShip)
  private
    FAiState: TAiState;
    FTarget: TSpaceActor;
    FAttackTimer: Single;
    FProvoked: Boolean;
    FPatrolPoints: TVector3Array;
    FCurrentPointIndex: Integer;
    FPatrolRadius: Single;
    FPatrolAngle: Single;
    // Управление
    FDesiredForward: Single;
    FDesiredRight: Single;
    FDesiredUp: Single;
    // Стрельба
    FAIShootDelay: Single;
    FShootAlignmentThreshold: Single;
    FLastShotTime: Single;
    // Тактика
    FManeuverPhase: Single;
    FFlankDirection: Integer;
    procedure FindTarget;
    procedure AvoidObstacles;
    procedure UpdatePatrol(DeltaTime: Single);
    procedure UpdateAttack(DeltaTime: Single);
    procedure ApplyControls;
    function IsAlignedToTarget(const TargetPos: TVector3; ThresholdDeg: Single): Boolean;
    function FindNearestShip(const ExcludeActor: TSpaceActor): TSpaceActor;
  public
    constructor Create(const AParent: TSpaceEngine; ShipClass_: TShipClass); reintroduce;
    procedure Update(const DeltaTime: Single); override;
    procedure OnCollision(const Actor: TSpaceActor); override;
    procedure AddPatrolPoint(const P: TVector3);
    procedure ClearPatrolPoints;
    property CurrentPatrolIndex: Integer read FCurrentPointIndex write FCurrentPointIndex;
    property PatrolPoints: TVector3Array read FPatrolPoints write FPatrolPoints;
  end;

implementation
uses uStation, uLaser;

{ TAiShip }
constructor TAiShip.Create(const AParent: TSpaceEngine; ShipClass_: TShipClass);
begin
  inherited Create(AParent, ShipClass_);
  // === ФИЗИКА ===
  if MaxSpeed < 1 then MaxSpeed := 25.0;
  TurnRate := 140;
  TurnResponse := 5;
  ThrottleResponse := 5;
  AlignToHorizon := True;
  DoCollision := True;
  // === ВИЗУАЛ ===
  EnergyTrail := 60.0;
  if TrailColor.a = 0 then
    TrailColor := ColorCreate(255, 180, 50, 255);
  // === ИНИЦИАЛИЗАЦИЯ ===
  FAiState := asPatrol;
  FTarget := nil;
  FAttackTimer := 0;
  FProvoked := False;
  FCurrentPointIndex := 0;
  SetLength(FPatrolPoints, 0);
  FPatrolRadius := 30 + Random(25);
  FPatrolAngle := Random * 2 * PI;
  FDesiredForward := 0;
  FDesiredRight := 0;
  FDesiredUp := 0;
  FLastShotTime := 0;
  // === ТАКТИКА ===
  FManeuverPhase := Random * 6.28;
  FFlankDirection := IfThen(Random < 0.5, -1, 1);
  // === ТОЧНОСТЬ ПО РЕЙТИНГУ ===
  case ShipRaiting of
    Elite:        begin FAIShootDelay := 0.30; FShootAlignmentThreshold := SHOOT_ALIGN_ELITE;  end;
    Deadly:       begin FAIShootDelay := 0.38; FShootAlignmentThreshold := 11.0; end;
    Dangerous:    begin FAIShootDelay := 0.45; FShootAlignmentThreshold := 14.0; end;
    Competent:    begin FAIShootDelay := 0.52; FShootAlignmentThreshold := 17.0; end;
    AboveAverage: begin FAIShootDelay := 0.60; FShootAlignmentThreshold := 20.0; end;
    else          begin FAIShootDelay := 0.70; FShootAlignmentThreshold := SHOOT_ALIGN_NOOB; end;
  end;
end;

procedure TAiShip.AddPatrolPoint(const P: TVector3);
begin
  SetLength(FPatrolPoints, Length(FPatrolPoints) + 1);
  FPatrolPoints[High(FPatrolPoints)] := P;
end;

procedure TAiShip.ClearPatrolPoints;
begin
  FPatrolPoints := nil;
  FCurrentPointIndex := 0;
end;

function TAiShip.FindNearestShip(const ExcludeActor: TSpaceActor): TSpaceActor;
var
  i: Integer;
  actor: TSpaceActor;
  dist, bestDist: Single;
begin
  Result := nil;
  bestDist := 150.0;
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    actor := Engine.Items[i];
    if (actor = nil) or (actor = Self) or (actor = ExcludeActor) or
       actor.IsDead or (actor.ShipType = Station) then Continue;
    if (actor is TSpaceShip) or (actor is TSpaceActor) then
    begin
      dist := Vector3Distance(Position, actor.Position);
      if dist < bestDist then
      begin
        bestDist := dist;
        Result := actor;
      end;
    end;
  end;
end;

procedure TAiShip.FindTarget;
var
  i: Integer;
  actor: TSpaceActor;
  dist, bestDist: Single;
  bestTarget: TSpaceActor;
begin
  bestTarget := nil;
  bestDist := AI_SCAN_RANGE;
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    actor := Engine.Items[i];
    if (actor = nil) or (actor = Self) or actor.IsDead then Continue;
    case ShipType of
      Pirate:
        if (actor.ShipType <> Pirate) and (actor.ShipType <> Station) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if dist < bestDist then begin bestDist := dist; bestTarget := actor; end;
        end;
      Police:
        if (actor.ShipType = Pirate) or (actor.ShipType = Wanted) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if dist < bestDist then begin bestDist := dist; bestTarget := actor; end;
        end;
      Traider:
        if FProvoked and (actor.ShipType <> Station) and (actor <> Self) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if (dist < bestDist) and (dist < 100) then
          begin
            bestDist := dist;
            bestTarget := actor;
          end;
        end;
    end;
  end;
  if bestTarget <> nil then
  begin
    FTarget := bestTarget;
    FAiState := asAttack;
    FAttackTimer := 0;
    FFlankDirection := IfThen(Random < 0.5, -1, 1);
  end;
end;

procedure TAiShip.AvoidObstacles;
var
  i: Integer;
  actor: TSpaceActor;
  toObj, forwardVec, rightVec, upVec, steerDir: TVector3;
  dist, dot, strength: Single;
begin
  forwardVec := GetForward();
  rightVec := GetRight();
  upVec := GetUp();
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    actor := Engine.Items[i];
    if (actor = nil) or (actor = Self) or (actor = FTarget) or actor.IsDead then Continue;
    toObj := Vector3Subtract(actor.Position, Position);
    dist := Vector3Length(toObj);
    if dist > AVOID_RADIUS then Continue;
    if dist < 0.1 then Continue;
    toObj := Vector3Normalize(toObj);
    dot := Vector3DotProduct(forwardVec, toObj);
    if dot > Cos(AVOID_CONE_DEG * DEG2RAD) then
    begin
      strength := (1.0 - (dist / AVOID_RADIUS)) * AVOID_STRENGTH;
      steerDir := Vector3Subtract(toObj, Vector3Scale(forwardVec, dot));
      if Vector3Length(steerDir) > 0.01 then
        steerDir := Vector3Normalize(steerDir)
      else
        steerDir := rightVec;
      FDesiredRight := FDesiredRight + Vector3DotProduct(steerDir, rightVec) * strength * 0.4;
      FDesiredUp    := FDesiredUp    + Vector3DotProduct(steerDir, upVec)    * strength * 0.4;
      FDesiredForward := FDesiredForward * (1.0 - strength * 0.5);
    end;
  end;
end;

function TAiShip.IsAlignedToTarget(const TargetPos: TVector3; ThresholdDeg: Single): Boolean;
var
  toTarget, forwardVec: TVector3;
  angle: Single;
begin
  toTarget := Vector3Normalize(Vector3Subtract(TargetPos, Position));
  forwardVec := GetForward();
  angle := ArcCos(Clamp(Vector3DotProduct(forwardVec, toTarget), -1.0, 1.0)) * RAD2DEG;
  Result := (angle < ThresholdDeg);
end;

procedure TAiShip.ApplyControls;
begin
  FDesiredForward := Clamp(FDesiredForward, -1.0, 1.0);
  FDesiredRight   := Clamp(FDesiredRight, -1.0, 1.0);
  FDesiredUp      := Clamp(FDesiredUp, -1.0, 1.0);
  InputForward := FDesiredForward * AI_INPUT_STEP;
  InputLeft := FDesiredRight * AI_INPUT_STEP;
  InputUp := FDesiredUp * AI_INPUT_STEP;
  InputRollRight := FDesiredRight * AI_INPUT_STEP * 0.4;
  InputPitchDown := 0;
  InputYawLeft := 0;
end;

procedure TAiShip.UpdatePatrol(DeltaTime: Single);
var
  targetPoint, toPoint: TVector3;
  dist: Single;
begin
  FindTarget;
  if FAiState = asAttack then Exit;
  if Length(FPatrolPoints) = 0 then
  begin
    FPatrolAngle := FPatrolAngle + 0.4 * DeltaTime;
    targetPoint := Vector3Create(
      Position.x + Cos(FPatrolAngle) * FPatrolRadius,
      Position.y + Sin(FPatrolAngle) * FPatrolRadius * 0.3,
      Position.z + Sin(FPatrolAngle) * FPatrolRadius
    );
  end
  else
    targetPoint := FPatrolPoints[FCurrentPointIndex];
  toPoint := Vector3Subtract(targetPoint, Position);
  dist := Vector3Length(toPoint);
  if dist > 12.0 then
  begin
    RotationToVector(targetPoint, False, 0.04);
    FDesiredForward := 0.7;
  end
  else
  begin
    if Length(FPatrolPoints) > 1 then
      FCurrentPointIndex := (FCurrentPointIndex + 1) mod Length(FPatrolPoints)
    else if ShipType <> Traider then
    begin
      FPatrolAngle := FPatrolAngle + 0.8 * DeltaTime;
      targetPoint := Vector3Create(
        FPatrolPoints[0].x + Cos(FPatrolAngle) * 25,
        FPatrolPoints[0].y,
        FPatrolPoints[0].z + Sin(FPatrolAngle) * 25
      );
      RotationToVector(targetPoint, False, 0.04);
    end;
    FDesiredForward := 0.2;
  end;
  FDesiredRight := 0;
  FDesiredUp := 0;
  AvoidObstacles;
  ApplyControls;
end;

// === ИСПРАВЛЕННАЯ ЛОГИКА: РАЗВОРОТ ПРИ ПЕРЕГРЕВЕ ===
procedure TAiShip.UpdateAttack(DeltaTime: Single);
var
  dist: Single;
  canShootNow: Boolean;
  predictedTargetPos: TVector3;
  timeFactor: Single;
  retreatDir: TVector3;
begin
  if (FTarget = nil) or FTarget.IsDead then
  begin
    if ShipType = Traider then FProvoked := False;
    FAiState := asPatrol;
    Exit;
  end;

  dist := Vector3Distance(Position, FTarget.Position);
  if dist > AI_LOSS_RANGE then
  begin
    if ShipType = Traider then FProvoked := False;
    FAiState := asPatrol;
    Exit;
  end;

  timeFactor := GetTime() * 1.5 + FAttackTimer;

  // === 🔥 ПРОВЕРКА ПЕРЕГРЕВА — ПЕРВЫМ ДЕЛОМ ===
  if IsLaserOverheated then
  begin
    // Вектор ОТ цели (направление отступления)
    retreatDir := Vector3Normalize(Vector3Subtract(Position, FTarget.Position));

    // 🔄 РАЗВОРАЧИВАЕМСЯ ОТ ЦЕЛИ, а не к ней!
    RotationToVector(Vector3Add(Position, retreatDir), False, 0.05);

    // Полный газ назад (относительно носа корабля)
    FDesiredForward := -0.85;
    // Активное уклонение вбок/вверх
    FDesiredRight := Sin(timeFactor * 2.2) * 0.85;
    FDesiredUp := Cos(timeFactor * 1.9) * 0.7;

    // Стрельба запрещена, пока перегрев
    AvoidObstacles;
    ApplyControls;
    Exit; // Пропускаем всю остальную логику атаки
  end;

  // === НОРМАЛЬНАЯ АТАКА (только если лазер ГОТОВ) ===

  // Упреждение для стрельбы
  predictedTargetPos := Vector3Add(FTarget.Position, Vector3Scale(FTarget.GetVelocity, 0.3));

  // Поворот к цели с упреждением
  RotationToVector(predictedTargetPos, False, 0.06);

  // Тактика "проход с фланга"
  if dist > AI_ATTACK_RANGE then
  begin
    // Далеко: агрессивный подлёт
    FDesiredForward := 0.95;
    FDesiredRight := Sin(timeFactor * 0.5) * 0.15;
    FDesiredUp := Cos(timeFactor * 0.4) * 0.10;
  end
  else if dist > AI_CLOSE_RANGE then
  begin
    // Боевая дистанция: подлёт + подготовка к фланговому проходу
    FDesiredForward := 0.75;
    FDesiredRight := Sin(timeFactor * 0.7) * 0.5;
    FDesiredUp := Cos(timeFactor * 0.6) * 0.4;
  end
  else
  begin
    // Близкий проход: резкий манёвр в сторону с сохранением инерции
    FDesiredForward := 0.4;
    FDesiredRight := Sin(timeFactor * 1.8) * 0.9;
    FDesiredUp := Cos(timeFactor * 1.5) * 0.8;
    FAttackTimer := FAttackTimer + DeltaTime * 1.2;
  end;

  // === СТРЕЛЬБА ===
  canShootNow := IsAlignedToTarget(predictedTargetPos, FShootAlignmentThreshold) and
                 (dist < 110) and (dist > 5) and
                 ((GetTime() - FLastShotTime) > FAIShootDelay);

  if canShootNow then
  begin
    Shoot;
    FLastShotTime := GetTime();
  end;

  AvoidObstacles;
  ApplyControls;
end;

procedure TAiShip.Update(const DeltaTime: Single);
begin
  if IsDead or IsDying then
  begin
    InputForward := 0; InputLeft := 0; InputUp := 0; InputRollRight := 0;
    inherited Update(DeltaTime);
    Exit;
  end;
  case FAiState of
    asPatrol:  UpdatePatrol(DeltaTime);
    asAttack:  UpdateAttack(DeltaTime);
  end;
  inherited Update(DeltaTime);
end;

procedure TAiShip.OnCollision(const Actor: TSpaceActor);
var
  Aggressor: TSpaceActor;
begin
  inherited OnCollision(Actor);
  if Actor = nil then Exit;
  if Actor is TLaser then
    Aggressor := (Actor as TLaser).Shooter
  else if Actor is TSpaceShip then
    Aggressor := Actor
  else
    Aggressor := nil;
  if Aggressor = nil then Exit;
  case ShipType of
    Traider:
      if Aggressor.ShipType <> Station then
      begin
        FProvoked := True;
        FTarget := Aggressor;
        FAiState := asAttack;
        FAttackTimer := 0;
        FFlankDirection := IfThen(Random < 0.5, -1, 1);
      end;
    Pirate:
      if (Aggressor.ShipType <> Pirate) and (Aggressor.ShipType <> Station) then
      begin
        FTarget := Aggressor;
        FAiState := asAttack;
        FAttackTimer := 0;
        FFlankDirection := IfThen(Random < 0.5, -1, 1);
      end;
    Police:
      if Aggressor.ShipType <> Station then
      begin
        FTarget := Aggressor;
        FAiState := asAttack;
        FAttackTimer := 0;
        FFlankDirection := IfThen(Random < 0.5, -1, 1);
      end;
  end;
end;

end.
