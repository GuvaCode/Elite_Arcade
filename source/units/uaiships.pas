unit uAiShips;
{$mode ObjFPC}{$H+}
interface
uses
  RayLib, RayMath, Classes, SysUtils, SpaceEngine, uSpaceShip, DigestMath, Math, uequipment;

const
  AI_INPUT_STEP      = 0.2;
  AI_SCAN_RANGE      = 300.0;
  AI_SHOOT_RANGE     = 120.0;
  AI_MIN_SHOOT_DIST  = 5.0;
  AI_CLOSE_RANGE     = 25.0;
  AI_LOSS_RANGE      = 400.0;
  AI_FLEE_RANGE      = 300.0;
  AVOID_RADIUS       = 50.0;
  AVOID_COS_THRESHOLD = 0.3; // ~72 градусов
  LASER_SPEED        = 70.0;
  DOCK_MIN_DISTANCE  = 30.0;
  POLICE_CHASE_RANGE = 500.0;   // Полиция преследует пиратов не дальше этой дистанции
  DOCK_WAIT_MIN      = 60.0;
  DOCK_WAIT_MAX      = 180.0;
  UNDOCK_DISTANCE    = 15.0;

type
  TAiState = (asPatrol, asChase, asAttack, asFlee, asReturn, asDocking, asDocked, asUndocking);

  TAiShip = class(TSpaceShip)
  private
    FAiState: TAiState;
    FTarget: TSpaceActor;
    FAggressor: TSpaceActor;
    FPatrolAngle: Single;
    FPatrolRadius: Single;
    FPatrolCenter: TVector3;
    FDesiredForward: Single;
    FDesiredRight: Single;
    FDesiredUp: Single;
    FShootDelay: Single;
    FShootThreshold: Single;
    FLastShotTime: Single;
    FFlyByPoint: TVector3;
    FVerticalDir: Single;
    FProvoked: Boolean;
    FPatrolPoints: array of TVector3;
    FPatrolIndex: Integer;
    FTargetStation: TSpaceActor;
    FRespawnTimer: Single;
    FIsDocked: Boolean;
    FDockPhase: Integer;
    FDockWaitTimer: Single;
    FUndockTarget: TSpaceActor;
    FBoostCooldown: Single;

    procedure PriorityUpdate(DeltaTime: Single);

    procedure DoPatrol(DeltaTime: Single);
    procedure DoChase(DeltaTime: Single);
    procedure DoAttack(DeltaTime: Single);
    procedure DoFlee(DeltaTime: Single);
    procedure DoReturn(DeltaTime: Single);
    procedure DoDocking(DeltaTime: Single);
    procedure DoUndocking(DeltaTime: Single);
    function IsStationAreaClear: Boolean;

    function FindBestTarget: TSpaceActor;
    function FindNearestStation: TSpaceActor;
    function CanShoot: Boolean;
    function IsAlignedTo(const Pos: TVector3; Threshold: Single): Boolean;
    function AngleTo(const Pos: TVector3): Single;
    procedure SteerTowards(const TargetPos: TVector3; DeltaTime: Single; RollBias: Single = 0.5);
    procedure AvoidObstacles;
    procedure ApplyInputs;
    procedure LeadShoot(TargetPos: TVector3; DeltaTime: Single);
  public
    constructor Create(const AParent: TSpaceEngine; ShipClass_: TShipClass); reintroduce;
    procedure Update(const DeltaTime: Single); override;
    procedure OnCollision(const Actor: TSpaceActor); override;
    procedure AddPatrolPoint(const P: TVector3);
    procedure ClearPatrolPoints;
    procedure JumpToPatrolPoint(Index: Integer);
    procedure ReturnToStation;
    procedure AttackTarget(const ATarget: TSpaceActor);
    property Target: TSpaceActor read FTarget;
  end;

implementation
uses uStation, uLaser, uMissle;

{ === Helpers === }

function SteerAngle(const Forward_, ToTarget: TVector3): Single;
var dot: Single;
begin
  dot := Vector3DotProduct(Forward_, ToTarget);
  Result := ArcCos(Clamp(dot, -1.0, 1.0)) * RAD2DEG;
end;

{ === TAiShip === }

constructor TAiShip.Create(const AParent: TSpaceEngine; ShipClass_: TShipClass);
begin
  inherited Create(AParent, ShipClass_);
  if MaxSpeed < 1 then MaxSpeed := 25.0;
  TurnRate := 160;
  TurnResponse := 6;
  ThrottleResponse := 5;
  AlignToHorizon := False;
  DoCollision := True;
  EnergyTrail := 60.0;
  if TrailColor.a = 0 then
    TrailColor := ColorCreate(255, 180, 50, 255);

  FAiState := asPatrol;
  FTarget := nil;
  FAggressor := nil;
  FProvoked := False;
  FPatrolAngle := Random * 2 * PI;
  FPatrolRadius := 40 + Random(30);
  FPatrolCenter := Position;
  FDesiredForward := 0;
  FDesiredRight := 0;
  FDesiredUp := 0;
  FLastShotTime := 0;
  FVerticalDir := IfThen(Random < 0.5, 1.0, -1.0);
  FTargetStation := nil;
  FRespawnTimer := 0;
  FIsDocked := False;
  FDockPhase := 0;
  FDockWaitTimer := 0;
  FUndockTarget := nil;
  FBoostCooldown := 5.0 + Random(10);

  case ShipRating of
    ratElite:        begin FShootThreshold := 3.0; end;
    ratDeadly:       begin FShootThreshold := 3.5; end;
    ratDangerous:    begin FShootThreshold := 4.0; end;
    ratCompetent:    begin FShootThreshold := 5.0; end;
    ratAboveAverage: begin FShootThreshold := 6.0; end;
    else              begin FShootThreshold := 8.0; end;
  end;
end;

procedure TAiShip.AddPatrolPoint(const P: TVector3);
begin
  SetLength(FPatrolPoints, Length(FPatrolPoints) + 1);
  FPatrolPoints[High(FPatrolPoints)] := P;
end;

procedure TAiShip.ClearPatrolPoints;
begin
  SetLength(FPatrolPoints, 0);
  FPatrolIndex := 0;
end;

procedure TAiShip.JumpToPatrolPoint(Index: Integer);
begin
  if (Index >= 0) and (Index < Length(FPatrolPoints)) then
  begin
    Position := FPatrolPoints[Index];
    FPatrolIndex := (Index + 1) mod Length(FPatrolPoints);
  end;
end;

procedure TAiShip.ReturnToStation;
begin
  FTarget := nil;
  FTargetStation := FindNearestStation;
  if FTargetStation <> nil then
  begin
    FDockPhase := 0;
    FAiState := asDocking;
  end
  else
    FAiState := asPatrol;
end;

procedure TAiShip.AttackTarget(const ATarget: TSpaceActor);
begin
  FTargetStation := FindNearestStation;
  if FTargetStation <> nil then
  begin
    Position := TSpaceStation(FTargetStation).DockSpavnPoint;
    Rotation := TSpaceStation(FTargetStation).Rotation;
    Velocity := Vector3Zero();
    DoCollision := False;
    FAiState := asUndocking;
  end;
end;

{ === Targeting === }

function TAiShip.FindBestTarget: TSpaceActor;
var
  i: Integer;
  actor: TSpaceActor;
  dist, bestDist: Single;
  best: TSpaceActor;
begin
  best := nil;
  bestDist := AI_SCAN_RANGE;
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    actor := Engine.Items[i];
    if (actor = nil) or (actor = Self) or actor.IsDead then Continue;
    if not actor.DoCollision then Continue;

    // Определяем врага по типу корабля
    case ShipType of
      Pirate, Enemy:
        if (actor.ShipType <> Pirate) and (actor.ShipType <> Enemy) and
           (actor.ShipType <> Station) and (actor.ShipType <> Neutral) and
           (actor.ShipType <> Asteroid) and (actor.ShipType <> Boulder) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if dist < bestDist then begin bestDist := dist; best := actor; end;
        end;
      Police:
        if (actor.ShipType = Pirate) or (actor.ShipType = Enemy) or (actor.ShipType = Wanted) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if (dist < bestDist) and (dist < POLICE_CHASE_RANGE) then
            begin bestDist := dist; best := actor; end;
        end;
      Traider:
        if FProvoked and (actor.ShipType <> Station) and (actor.ShipType <> Traider) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if (dist < bestDist) and (dist < 120) then begin bestDist := dist; best := actor; end;
        end;
    end;
  end;
  Result := best;
end;

function TAiShip.FindNearestStation: TSpaceActor;
var
  i: Integer;
  dist, bestDist: Single;
begin
  Result := nil;
  bestDist := 100000.0;
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    if Engine.Items[i] is TSpaceStation then
    begin
      dist := Vector3Distance(Position, Engine.Items[i].Position);
      if dist < bestDist then begin bestDist := dist; Result := Engine.Items[i]; end;
    end;
  end;
end;

function TAiShip.IsStationAreaClear: Boolean;
var
  i: Integer;
  actor: TSpaceActor;
  dist: Single;
begin
  Result := True;
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    actor := Engine.Items[i];
    if (actor = nil) or (actor = Self) or not (actor is TAiShip) then Continue;
    if TAiShip(actor).FAiState in [asDocking, asUndocking] then
    begin
      dist := Vector3Distance(Position, actor.Position);
      if dist < DOCK_MIN_DISTANCE then
      begin
        Result := False;
        Exit;
      end;
    end;
  end;
end;

{ === Steering === }

function TAiShip.AngleTo(const Pos: TVector3): Single;
var toTarget: TVector3;
begin
  toTarget := Vector3Subtract(Pos, Position);
  if Vector3LengthSqr(toTarget) < 0.001 then begin Result := 0; Exit; end;
  toTarget := Vector3Normalize(toTarget);
  Result := SteerAngle(GetForward(), toTarget);
end;

function TAiShip.IsAlignedTo(const Pos: TVector3; Threshold: Single): Boolean;
begin
  Result := AngleTo(Pos) < Threshold;
end;

procedure TAiShip.SteerTowards(const TargetPos: TVector3; DeltaTime: Single; RollBias: Single);
var
  toTarget, forward_, right_, up_: TVector3;
  dRight, dUp, dForward, angle: Single;
begin
  toTarget := Vector3Subtract(TargetPos, Position);
  if Vector3LengthSqr(toTarget) < 0.001 then Exit;
  toTarget := Vector3Normalize(toTarget);

  forward_ := GetForward();
  right_ := GetRight();
  up_ := GetUp();

  dForward := Vector3DotProduct(toTarget, forward_);
  dRight   := Vector3DotProduct(toTarget, right_);
  dUp      := Vector3DotProduct(toTarget, up_);

  // Yaw — пропорциональный поворот к цели
  // dRight = sin(angle), линейная зависимость вместо Sqrt
  angle := ArcSin(Clamp(dRight, -1.0, 1.0));
  InputYawLeft := Clamp(-angle / (30.0 * DEG2RAD) * RollBias, -1.0, 1.0);

  // Pitch — пропорциональный поворот вверх/вниз
  angle := ArcSin(Clamp(dUp, -1.0, 1.0));
  InputPitchDown := Clamp(-angle / (30.0 * DEG2RAD) * 0.6, -1.0, 1.0);

  // Throttle — плавное управление скоростью
  if dForward > 0.7 then
    FDesiredForward := 0.9
  else if dForward > 0.0 then
    FDesiredForward := 0.3 + 0.6 * dForward
  else
    FDesiredForward := 0.15;
end;

procedure TAiShip.AvoidObstacles;
var
  i: Integer;
  actor: TSpaceActor;
  toObj, forward_, right_, up_, steerDir: TVector3;
  dist, dot, strength: Single;
begin
  forward_ := GetForward();
  right_ := GetRight();
  up_ := GetUp();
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
    dot := Vector3DotProduct(forward_, toObj);
    if dot > AVOID_COS_THRESHOLD then
    begin
      strength := (1.0 - (dist / AVOID_RADIUS));
      steerDir := Vector3Subtract(toObj, Vector3Scale(forward_, dot));
      if Vector3LengthSqr(steerDir) > 0.0001 then
        steerDir := Vector3Normalize(steerDir)
      else
        steerDir := right_;
      FDesiredRight := FDesiredRight + Vector3DotProduct(steerDir, right_) * strength * 0.5;
      FDesiredUp    := FDesiredUp    + Vector3DotProduct(steerDir, up_)    * strength * 0.5;
      FDesiredForward := FDesiredForward * (1.0 - strength * 0.3);
    end;
  end;
end;

procedure TAiShip.ApplyInputs;
begin
  FDesiredForward := Clamp(FDesiredForward, -1.0, 1.0);
  FDesiredRight   := Clamp(FDesiredRight, -1.0, 1.0);
  FDesiredUp      := Clamp(FDesiredUp, -1.0, 1.0);
  InputForward := FDesiredForward * AI_INPUT_STEP;
  InputLeft    := FDesiredRight * AI_INPUT_STEP;
  InputUp      := FDesiredUp * AI_INPUT_STEP;
end;

function TAiShip.CanShoot: Boolean;
begin
  Result := DoCollision and (not IsLaserOverheated) and
            (not IsDying) and (ShootTimer <= 0);
end;

procedure TAiShip.LeadShoot(TargetPos: TVector3; DeltaTime: Single);
var
  dist, leadTime, angle: Single;
  predictedPos: TVector3;
  shootThreshold: Single;
begin
  dist := Vector3Distance(Position, TargetPos);
  if dist < AI_MIN_SHOOT_DIST then Exit;

  leadTime := Clamp(dist / LASER_SPEED, 0.0, 2.0);
  predictedPos := Vector3Add(TargetPos, Vector3Scale(FTarget.GetVelocity, leadTime));

  // Строгий порог: AI стреляет только когда точно смотрит на цель
  // Ближе = строже (3° на близкой дистанции, 5° на дальней)
  shootThreshold := 2.0 + 3.0 * Min(dist / AI_SHOOT_RANGE, 1.0);

  angle := AngleTo(predictedPos);
  if CanShoot and (angle < shootThreshold) and (dist < AI_SHOOT_RANGE) then
  begin
    Shoot;
    FLastShotTime := GetTime();
  end;
end;

{ === AI States === }

procedure TAiShip.DoPatrol(DeltaTime: Single);
var
  targetPoint: TVector3;
  dist: Single;
begin
  AlignToHorizon := True;

  // Ищем цель
  FTarget := FindBestTarget;
  if FTarget <> nil then
  begin
    FAiState := asChase;
    FVerticalDir := IfThen(Random < 0.5, 1.0, -1.0);
    if not BoostActive then
      ActivateBoost;
    Exit;
  end;

  // Патрулируем
  if Length(FPatrolPoints) > 0 then
    targetPoint := FPatrolPoints[FPatrolIndex]
  else
  begin
    // Генерируем случайную точку впереди
    targetPoint := Vector3Add(Position, Vector3Create(
      (Random - 0.5) * 200,
      (Random - 0.5) * 50,
      100 + Random * 150
    ));
  end;

  dist := Vector3Distance(Position, targetPoint);
  if dist < 20.0 then
  begin
    if Length(FPatrolPoints) >= 1 then
    begin
      FPatrolIndex := (FPatrolIndex + 1) mod Length(FPatrolPoints);
      // Дошли до последней точки — стыкуемся (только торговцы)
      if (FPatrolIndex = 0) and (ShipType = Traider) then
      begin
        FTargetStation := FindNearestStation;
        if (FTargetStation <> nil) and IsStationAreaClear then
        begin
          FDockPhase := 0;
          FAiState := asDocking;
          Exit;
        end;
      end;
    end
    else
      FPatrolCenter := Position;
  end;

  SteerTowards(targetPoint, DeltaTime, 0.3);
  AvoidObstacles;
  ApplyInputs;
end;

procedure TAiShip.DoChase(DeltaTime: Single);
var
  dist: Single;
begin
  AlignToHorizon := False;

  if (FTarget = nil) or FTarget.IsDead then
  begin
    FAiState := asPatrol;
    Exit;
  end;

  dist := Vector3Distance(Position, FTarget.Position);
  if dist > AI_LOSS_RANGE then
  begin
    FAiState := asPatrol;
    FTarget := nil;
    Exit;
  end;

  // Переключаемся на атаку когда достаточно близко
  if dist < AI_SHOOT_RANGE then
  begin
    FAiState := asAttack;
    Exit;
  end;

  // Летим к цели на полной скорости
  FDesiredForward := 1.0;
  SteerTowards(FTarget.Position, DeltaTime, 0.4);
  AvoidObstacles;
  ApplyInputs;
end;

procedure TAiShip.DoAttack(DeltaTime: Single);
var
  dist: Single;
  toTarget, flyByDest: TVector3;
begin
  AlignToHorizon := False;

  if (FTarget = nil) or FTarget.IsDead then
  begin
    FAiState := asPatrol;
    FTarget := nil;
    Exit;
  end;

  dist := Vector3Distance(Position, FTarget.Position);

  // Потеряли цель
  if dist > AI_LOSS_RANGE then
  begin
    FAiState := asPatrol;
    FTarget := nil;
    Exit;
  end;

  // Слишком низкое здоровье — бежим
  if (HullHealth + ShieldHealth) < (MaxShield + MaxHull) * 0.25 then
  begin
    FAiState := asFlee;
    if not BoostActive then
      ActivateBoost;
    Exit;
  end;

  // Перегрелись — отходим
  if IsLaserOverheated then
  begin
    // Улетаем прочь на 150 юнитов
    toTarget := Vector3Normalize(Vector3Subtract(Position, FTarget.Position));
    flyByDest := Vector3Add(Position, Vector3Scale(toTarget, 150));
    flyByDest := Vector3Add(flyByDest, Vector3Scale(GetUp(), FVerticalDir * 30));
    SteerTowards(flyByDest, DeltaTime, 0.6);
    FDesiredForward := 1.0;
    AvoidObstacles;
    ApplyInputs;
    Exit;
  end;

  // Стреляем
  LeadShoot(FTarget.Position, DeltaTime);

  // Подходим ближе или пролетаем мимо
  if dist > AI_SHOOT_RANGE then
  begin
    // Подходим
    FDesiredForward := 0.8;
    SteerTowards(FTarget.Position, DeltaTime, 0.5);
  end
  else if dist < AI_CLOSE_RANGE then
  begin
    // Пролетаем мимо — летим в сторону от цели
    toTarget := Vector3Normalize(Vector3Subtract(Position, FTarget.Position));
    flyByDest := Vector3Add(Position, Vector3Scale(toTarget, 80));
    flyByDest := Vector3Add(flyByDest, Vector3Scale(GetUp(), FVerticalDir * 30));
    SteerTowards(flyByDest, DeltaTime, 0.8);
    FDesiredForward := 1.0;

    // Меняем вертикальное направление для следующего захода
    if AngleTo(flyByDest) < 30 then
      FVerticalDir := -FVerticalDir;
  end
  else
  begin
    // В зоне стрельбы — балансируем дистанцию
    // Если летим от цели — замедляемся для разворота
    if Vector3DotProduct(GetForward(), Vector3Normalize(Vector3Subtract(FTarget.Position, Position))) < 0 then
      FDesiredForward := 0.1
    else
      FDesiredForward := 0.5;
    SteerTowards(FTarget.Position, DeltaTime, 0.5);
  end;

  AvoidObstacles;
  ApplyInputs;
end;

procedure TAiShip.DoFlee(DeltaTime: Single);
var
  dist: Single;
  station, fleeTarget: TSpaceActor;
  fleeDir: TVector3;
begin
  AlignToHorizon := False;

  // Проверяем дистанцию до врага
  if (FTarget <> nil) and (not FTarget.IsDead) then
    dist := Vector3Distance(Position, FTarget.Position)
  else
    dist := AI_FLEE_RANGE + 1;

  // Убежали достаточно далеко — патрулируем
  if dist > AI_FLEE_RANGE then
  begin
    FAiState := asPatrol;
    FTarget := nil;
    Exit;
  end;

  // Восстановились — патрулируем
  if (HullHealth + ShieldHealth) > (MaxShield + MaxHull) * 0.5 then
  begin
    FAiState := asPatrol;
    FTarget := nil;
    Exit;
  end;

  // Ищем станцию для ремонта
  station := FindNearestStation;
  if station <> nil then
  begin
    SteerTowards(station.Position, DeltaTime, 0.3);
    if Vector3Distance(Position, station.Position) < 40 then
    begin
      FAiState := asReturn;
      Exit;
    end;
  end
  else if (FTarget <> nil) and (not FTarget.IsDead) then
  begin
    fleeDir := Vector3Normalize(Vector3Subtract(Position, FTarget.Position));
    fleeTarget := TSpaceActor.Create(Engine);
    fleeTarget.Position := Vector3Add(Position, Vector3Scale(fleeDir, 200));
    SteerTowards(fleeTarget.Position, DeltaTime, 0.5);
    fleeTarget.Free;
  end;

  FDesiredForward := 1.0;
  FDesiredRight := Sin(GetTime() * 2.0) * 0.4;
  FDesiredUp := Cos(GetTime() * 1.7) * 0.3;
  AvoidObstacles;
  ApplyInputs;
end;

procedure TAiShip.DoReturn(DeltaTime: Single);
var
  station: TSpaceActor;
  dist: Single;
begin
  AlignToHorizon := True;

  // Восстановились — патрулируем
  if (ShieldHealth + HullHealth) > (MaxShield + MaxHull) * 0.7 then
  begin
    FAiState := asPatrol;
    FPatrolCenter := Position;
    if ShipType = Traider then FProvoked := False;
    Exit;
  end;

  station := FindNearestStation;
  if station <> nil then
  begin
    dist := Vector3Distance(Position, station.Position);
    if dist > 40 then
    begin
      FDesiredForward := 0.85;
      SteerTowards(station.Position, DeltaTime, 0.3);
    end
    else
    begin
      // Кружим вокруг станции
      FPatrolAngle := FPatrolAngle + 0.5 * DeltaTime;
      SteerTowards(Vector3Create(
        station.Position.x + Cos(FPatrolAngle) * 25,
        station.Position.y + 5,
        station.Position.z + Sin(FPatrolAngle) * 25
      ), DeltaTime, 0.3);
      FDesiredForward := 0.3;
    end;
  end
  else
    FDesiredForward := 0.3;

  AvoidObstacles;
  ApplyInputs;
end;

procedure TAiShip.DoDocking(DeltaTime: Single);
var
  dist, angle: Single;
  dockPoint, toPoint: TVector3;
begin
  AlignToHorizon := False;

  if FTargetStation = nil then
  begin
    FAiState := asPatrol;
    Exit;
  end;

  dockPoint := TSpaceStation(FTargetStation).DockSpavnPoint;
  toPoint := TSpaceStation(FTargetStation).ToPoint;

  if FDockPhase = 0 then
  begin
    dist := Vector3Distance(Position, toPoint);
    if dist < 2.0 then
    begin
      FDockPhase := 1;
      DoCollision := False;
      Exit;
    end;
    FDesiredForward := 0.7;
    SteerTowards(toPoint, DeltaTime, 0.3);
    AvoidObstacles;
    ApplyInputs;
  end
  else
  begin
    dist := Vector3Distance(Position, dockPoint);
    if dist < 1.0 then
    begin
      FIsDocked := True;
      FDockWaitTimer := DOCK_WAIT_MIN + Random * (DOCK_WAIT_MAX - DOCK_WAIT_MIN);
      FAiState := asDocked;
      Visible := False;
      DoCollision := False;
      FDesiredForward := 0;
      Velocity := Vector3Zero();
      InputForward := 0;
      InputLeft := 0;
      InputUp := 0;
      Exit;
    end;

    angle := AngleTo(dockPoint);

    if angle > 5.0 then
    begin

      FDesiredForward := 0.5;
      SteerTowards(dockPoint, DeltaTime, 0.5);
    end
    else
    begin
      FDesiredForward := 0.3;
      InputYawLeft := 0;
      InputPitchDown := 0;
    end;

    ApplyInputs;
  end;
end;

procedure TAiShip.DoUndocking(DeltaTime: Single);
var
  toPoint: TVector3;
  dist: Single;
begin
  AlignToHorizon := False;

  if FTargetStation = nil then
  begin
    DoCollision := True;
    FAiState := asPatrol;
    Exit;
  end;

  toPoint := TSpaceStation(FTargetStation).ToPoint;
  dist := Vector3Distance(Position, toPoint);

  if dist < 2.0 then
  begin
    DoCollision := True;
    FTargetStation := nil;
    FDockPhase := 0;
    FAiState := asPatrol;
    FPatrolCenter := Position;
    Exit;
  end;

  FDesiredForward := 0.9;
  FDesiredRight := 0;
  FDesiredUp := 0;
  ApplyInputs;
end;

{ === Priority Update === }

procedure TAiShip.PriorityUpdate(DeltaTime: Single);
var stateStr, targetName: String;
begin
  FDesiredForward := 0;
  FDesiredRight := 0;
  FDesiredUp := 0;
  InputRollRight := 0;
  InputPitchDown := 0;
  InputYawLeft := 0;

  // Высший приоритет: проверка на потерю здоровья → бегство
  if (HullHealth + ShieldHealth) < (MaxShield + MaxHull) * 0.25 then
  begin
    if FAiState <> asFlee then
    begin
      FAiState := asFlee;
      FTarget := FAggressor;
      if not BoostActive then
        ActivateBoost;
    end;
  end;

  case FAiState of
    asPatrol: stateStr := 'PATROL';
    asChase:  stateStr := 'CHASE';
    asAttack: stateStr := 'ATTACK';
    asFlee:   stateStr := 'FLEE';
    asReturn: stateStr := 'RETURN';
    asDocking: stateStr := 'DOCKING';
    asDocked: stateStr := 'DOCKED';
    asUndocking: stateStr := 'UNDOCKING';
  end;

  if FTarget <> nil then
    targetName := Format(' [Target Dist:%.0f]',
      [Vector3Distance(Position, FTarget.Position)])
  else
    targetName := ' [NoTarget]';
 {
  TraceLog(LOG_INFO, PChar(Format('AI %s%s Pos:(%.0f,%.0f,%.0f) HP:%.0f/%.0f Yaw:%.2f Fwd:%.2f',
    [stateStr, targetName, Position.x, Position.y, Position.z,
     HullHealth, ShieldHealth, InputYawLeft, InputForward])));
   }
  case FAiState of
    asPatrol: DoPatrol(DeltaTime);
    asChase:  DoChase(DeltaTime);
    asAttack: DoAttack(DeltaTime);
    asFlee:   DoFlee(DeltaTime);
    asReturn: DoReturn(DeltaTime);
    asDocking: DoDocking(DeltaTime);
    asDocked: ; // handled in Update
    asUndocking: DoUndocking(DeltaTime);
  end;
end;

{ === Public Interface === }

procedure TAiShip.Update(const DeltaTime: Single);
begin
  // Ожидание на станции после стыковки
  if FIsDocked then
  begin
    FDockWaitTimer := FDockWaitTimer - DeltaTime;
    if FDockWaitTimer <= 0 then
    begin
      if IsStationAreaClear then
      begin
        FIsDocked := False;
        Visible := True;
        DoCollision := False;
        if FTargetStation <> nil then
        begin
          Position := TSpaceStation(FTargetStation).DockSpavnPoint;
          Rotation := TSpaceStation(FTargetStation).Rotation;
          Velocity := Vector3Zero();
          FDesiredForward := 0;
          FDesiredRight := 0;
          FDesiredUp := 0;
          InputForward := 0;
          InputLeft := 0;
          InputUp := 0;
          InputRollRight := 0;
          InputPitchDown := 0;
          InputYawLeft := 0;
        end;
        FAiState := asUndocking;
      end
      else
        FDockWaitTimer := 5.0;
    end;
    Exit;
  end;

  if IsDead or IsDying then
  begin
    InputForward := 0; InputLeft := 0; InputUp := 0;
    InputRollRight := 0; InputPitchDown := 0; InputYawLeft := 0;
    inherited Update(DeltaTime);
    Exit;
  end;

  PriorityUpdate(DeltaTime);

  // Буст: выключаем если не погоня/побег
  if BoostActive and (FAiState <> asChase) and (FAiState <> asFlee) then
    DeactivateBoost;

  // Обновляем таймер стрельбы
  if ShootTimer > 0 then
    ShootTimer := ShootTimer - DeltaTime;

  inherited Update(DeltaTime);
end;

procedure TAiShip.OnCollision(const Actor: TSpaceActor);
var
  Aggressor: TSpaceActor;
begin
  inherited OnCollision(Actor);
  if Actor = nil then Exit;

  // Определяем агрессора
  if Actor is TLaser then
    Aggressor := TLaser(Actor).Shooter
  else if Actor is TMissile then
    Aggressor := Actor.ParentActor
  else if Actor is TSpaceShip then
    Aggressor := Actor
  else
    Exit;

  if (Aggressor = nil) or (Aggressor = Self) then Exit;
  if Aggressor.IsDead then Exit;

  FAggressor := Aggressor;

  // Реакция на атаку в зависимости от типа корабля
  case ShipType of
    Traider:
      if (Aggressor.ShipType <> Station) and (Aggressor.ShipType <> Traider) then
      begin
        FProvoked := True;
        FTarget := Aggressor;
        FAiState := asChase;
      end;
    Pirate, Enemy:
      if (Aggressor.ShipType <> Pirate) and (Aggressor.ShipType <> Enemy) and
         (Aggressor.ShipType <> Station) then
      begin
        FTarget := Aggressor;
        FAiState := asChase;
      end;
    Police:
      if (Aggressor.ShipType <> Station) and (Aggressor.ShipType <> Police) then
      begin
        Aggressor.ShipType := Wanted;
        FTarget := Aggressor;
        FAiState := asChase;
      end;
  end;
end;

end.
