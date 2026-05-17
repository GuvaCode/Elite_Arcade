unit uMissle;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, RayLib, RayMath, SpaceEngine, uSpaceShip, DigestMath, Math;

type
  TMissile = class(TSpaceShip)  // Наследуем от TSpaceShip
  private
    FTarget: TSpaceActor;           // Цель ракеты
    FSpeed: Single;                 // Скорость ракеты
    FDamage: Single;                // Урон ракеты
    FLifeTime: Single;              // Время жизни ракеты
    FLastTargetPos: TVector3;       // Предыдущая позиция цели для предсказания
    FPredictionFactor: Single;      // Фактор предсказания движения цели
  public
    constructor Create(const AParent: TSpaceEngine; const APosition: TVector3;
                       const ATarget: TSpaceActor; const ADirection: TVector3;
                       ADamage: Single = 50.0; ASpeed: Single = 1.0);
    procedure Update(const DeltaTime: Single); override;
    procedure Render; override;
    procedure OnCollision(const Actor: TSpaceActor); override;
  end;

implementation

uses uLaser;

{ TMissile }

constructor TMissile.Create(const AParent: TSpaceEngine; const APosition: TVector3;
                           const ATarget: TSpaceActor; const ADirection: TVector3;
                           ADamage: Single = 50.0; ASpeed: Single = 1.0);
begin
  inherited Create(AParent, scMissle);

  // Настройки ракеты
  FTarget := ATarget;
  FSpeed := ASpeed;
  FDamage := ADamage;
  FLifeTime := 20.0;
  FLastTargetPos := APosition;
  FPredictionFactor := 0.3;  // 30% предсказания движения цели
  TrailColor := RED;
  LaserColor := RED;
  // Физические параметры

  Position := APosition;
  MaxSpeed := ASpeed;
  DoCollision := True;
  AlignToHorizon := False;

  // Устанавливаем начальную скорость
  Velocity := Vector3Scale(ADirection, FSpeed);

  // Поворачиваем ракету в направлении движения
  RotationToVector(Vector3Add(Position, ADirection), False, 1.0);

  // Настройки управления
  TurnRate := 180;
  TurnResponse := 10;
  ThrottleResponse := 20;

  // Обнуляем все входы
  InputForward := 0;
  InputLeft := 0;
  InputUp := 0;
  InputYawLeft := 0;
  InputPitchDown := 0;
  InputRollRight := 0;
end;

procedure TMissile.Update(const DeltaTime: Single);
var
  TargetPos, TargetVelocity, PredictedPos: TVector3;
  desiredForward: Single;
  DistanceToTarget: Single;
  TurnIntensity: Single;
begin
  inherited Update(DeltaTime);
  // Обновляем время жизни
  FLifeTime := FLifeTime - DeltaTime;
  EnergyTrail := 30;
  // Если время жизни истекло - удаляем
  if FLifeTime <= 0 then
  begin
    Dead;
    Exit;
  end;

  // Проверяем цель
  if (FTarget = nil) or (FTarget.IsDead) then
  begin
    Dead;
    Exit;
  end;

  // Получаем позицию и скорость цели
  TargetPos := FTarget.Position;
  TargetVelocity := Vector3Subtract(TargetPos, FLastTargetPos);
  FLastTargetPos := TargetPos;

  // Предсказываем позицию цели (упреждение)
  if Vector3Length(TargetVelocity) > 0.1 then
  begin
    PredictedPos := Vector3Add(TargetPos, Vector3Scale(TargetVelocity, FPredictionFactor));
  end
  else
  begin
    PredictedPos := TargetPos;
  end;

  // Расстояние до цели
  DistanceToTarget := Vector3Distance(Position, PredictedPos);

  // ========== ПОВОРОТ К ЦЕЛИ ==========
  // Чем ближе к цели, тем слабее поворот (чтобы не болтало)
  if DistanceToTarget > 10 then
    TurnIntensity := 0.20
  else if DistanceToTarget > 5 then
    TurnIntensity := 0.10
  else
    TurnIntensity := 0.5;
  TurnIntensity := 0.5;
  RotationToVector(PredictedPos, False, TurnIntensity);

  // ========== ДВИЖЕНИЕ ВПЕРЕД ==========
  desiredForward := 1.0;
  InputForward := SmoothDamp(InputForward, desiredForward, ThrottleResponse, DeltaTime);

  // Обнуляем ненужные входы
  InputLeft := 0;
  InputUp := 0;
  InputYawLeft := 0;
  InputPitchDown := 0;
  InputRollRight := 0;

  InputForward := Clamp(InputForward, 0, 1.0);

  // Если подлетели очень близко - взрываемся
  if DistanceToTarget < 0.1 then
  begin
    if FTarget is TSpaceShip then
      TSpaceShip(FTarget).ApplyDamage(FDamage, Self);
    Dead;
    Exit;
  end;




  // Вызываем родительский Update
  //inherited Update(DeltaTime);




end;

procedure TMissile.Render;
begin

  inherited Render;
end;

procedure TMissile.OnCollision(const Actor: TSpaceActor);
begin
  // Пропускаем лазеры
  if Actor is TLaser then Exit;

  // Если попали в цель - наносим урон и удаляем ракету
  if Actor = FTarget then
  begin
    if Actor is TSpaceShip then
      TSpaceShip(Actor).ApplyDamage(FDamage, Self);
    Dead;
    Exit;
  end;

  // Если столкнулись с другим объектом - просто удаляем ракету
  if (Actor <> Self) then
    Dead;
end;

end.
