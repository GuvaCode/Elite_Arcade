unit SpaceEngine;

{$mode ObjFPC}{$H+}

interface

uses
  raylib, raymath, rlgl, Math, DigestMath,
  Classes, SysUtils, r3d, Dust, Enhanced, ModelManager;

var
  GlobalModelManager: TModelManager; // Глобальный менеджер моделей

type
  TColliderType = (ctSphere, ctCapsule, ctMesh);   // Типы коллайдеров для столкновений
  TActorType = (Unknow, Asteroid, Boulder, Police, Station, Neutral, Traider, Pirate, Missle, Beacon, Container, Enemy, Wanted, Planet);  // Типы космических объектов/кораблей
  TCapsuleVector = (cvForward, cvUp);
  // Затычка классов для взаимных ссылок
  TSpaceActor = class;

  { TSpaceCrosshair }
  // Класс для отображения прицела в 3D пространстве
  TSpaceCrosshair = class
  private
    FCrosshairColor: TColorB;  // Цвет прицела
    FCrosshairModel: TModel;   // 3D модель прицела
  public
    // Создание прицела с загрузкой модели из файла
    constructor Create(const modelFileName: PChar); virtual;
    destructor Destroy; override;
    // Позиционирование прицела на акторе с заданным расстоянием
    procedure PositionCrosshairOnActor(const Actor: TSpaceActor; distance: Single);
    // Отрисовка прицела с эффектом добавления
    procedure DrawCrosshair;
    property CrosshairColor: TColorB read FCrosshairColor write FCrosshairColor;
  end;

  { TSpaceCamera }
  // Класс 3D камеры с плавным перемещением
  TSpaceCamera = class
  private
    FSmoothPosition: TVector3;  // Сглаженная позиция камеры
    FSmoothTarget: TVector3;    // Сглаженная цель камеры
    FSmoothUp: TVector3;        // Сглаженный вектор "вверх"
  public
    Camera: TCamera3D;          // Базовая камера Raylib
    // Создание камеры с указанием типа проекции и угла обзора
    constructor Create(isPerspective:boolean; fieldOfView: single); virtual;
    // Начало 3D-рендеринга
    procedure BeginDrawing;
    // Завершение 3D-рендеринга
    procedure EndDrawing;
    // Плавное следование камеры за актором
    procedure FollowActor(const Actor: TSpaceActor; deltaTime: Single);
    //
    procedure FollowActorInDistace(const Actor: TSpaceActor; deltaTime: Single; Distance: Single = 0.25);

    // Плавное перемещение камеры в указанную позицию
    procedure MoveTo(position_, target, up: TVector3; deltaTime: Single);
    // Мгновенное установление позиции камеры
    procedure SetPosition(position_, target, up: TVector3);
    // Получение текущей позиции камеры
    function GetPosition: TVector3;
    // Получение текущей цели камеры
    function GetTarget: TVector3;
    // Получение текущего вектора "вверх"
    function GetUp: TVector3;
    // Получение угла обзора камеры
    function GetFovy: Single;
  end;

  { TSpaceEngine }
  // Основной класс игрового движка космического симулятора
  TSpaceEngine = class
  private
    FActorList: TList;          // Список активных акторов
    FDeadActorList: TList;      // Список уничтоженных акторов
    FModelManager: TModelManager;
    FMouseForFly: Boolean;      // Флаг управления мышью
    FMouseXInversion: Boolean;
    FSpaceDust: TSpaceDust;     // Эффект космической пыли
    // Получение количества акторов
    function GetCount: Integer;
    // Получение актора по индексу
    function GetModelActor(const Index: Integer): TSpaceActor;
  public
    CrosshairNear, CrosshairFar: TSpaceCrosshair;  // Ближний и дальний прицелы
    constructor Create;
    destructor Destroy; override;
    // Добавление актора в движок
    procedure Add(const ModelActor: TSpaceActor);
    // Удаление актора из движка
    procedure Remove(const ModelActor: TSpaceActor);
    // Перемещение актора в другой движок
    procedure Change(ModelActor: TSpaceActor; Dest: TSpaceEngine);
    // Обновление состояния движка
    procedure Update(DeltaTime: Single; DustViewPosition: TVector3);
    // Отрисовка сцены
    procedure Render(Camera: TSpaceCamera; ShowDebugAxes, ShowDebugRay: Boolean; DustVelocity: TVector3; DustDrawDots: boolean);
    // Проверка столкновений
    procedure Collision;
    // Очистка всех акторов
    procedure Clear;
    // Очистка уничтоженных акторов
    procedure ClearDeadActor;
    // Применение управления к кораблю
    procedure ApplyInputToShip(Ship: TSpaceActor; Step: Single);
    property MouseForFly: Boolean read FMouseForFly write FMouseForFly;
    property MouseXInversion: Boolean read FMouseXInversion write FMouseXInversion;
    property Items[const Index: Integer]: TSpaceActor read GetModelActor; default;
    property Count: Integer read GetCount;
    property ModelManager: TModelManager read FModelManager;
  end;

  { TSpaceActor }
   // Базовый класс для всех объектов в космосе
   TSpaceActor = class
   private
     FAABB: TBoundingBox;
     FCapsuleHeight: Single;
     FCapsuleRadius: Single;
     FCapsuleVector: TCapsuleVector;
     FCurrentSpeed: Single;       // Текущая скорость (для плавного изменения)
     FActorIndex: Integer;        // Индекс актора
     FAlignToHorizon: Boolean;    // Флаг выравнивания к горизонту
     FColliderType: TColliderType;// Тип коллайдера
     FDoCollision: Boolean;       // Флаг обработки столкновений
     FEnhancedCollider: TEnhancedCollider;
     FEnhancedModel: TModel;
     FIsStatic: Boolean;          // Флаг статичности (неподвижный объект)
     FIsTrigger: Boolean;         // Флаг триггера (объект не создает физической реакции)
     FLastCollisionTime: Single;  // Время последнего столкновения
     FEngine: TSpaceEngine;       // Ссылка на движок
     FMaxSpeed: Single;           // Максимальная скорость
     FModel: TR3D_Model;
     FModelRef: TModelRef;     // вместо FModel
     FModelPath: string;  // Храним путь к модели
     FModelTransform: TMatrix;    // Матрица трансформации модели

     FProjection: TVector4;       // Проекционные параметры
     FActorType: TActorType;      // Тип корабля/объекта
     // Плавные значения ввода управления

     FPosition: TVector3;         // Позиция в мире
     FRotation: TQuaternion;      // Вращение (кватернион)
     FScale: Single;              // Масштаб
     FSphereRadius: Single;       // Радиус сферического коллайдера
     FCapsule: TR3D_Capsule;      // Капсульный коллайдер
     FTag: Integer;               // Произвольная метка
     FIsDead: Boolean;            // Флаг уничтожения
     FThrottleResponse: Single;   // Отзывчивость двигателя
     FTrailColor: TColorB;        // Цвет следа
     FTurnRate: Single;           // Скорость поворота
     FTurnResponse: Single;       // Отзывчивость поворотов

     FVelocity: TVector3;         // Вектор скорости
     FVisualRotation: TQuaternion;// Визуальное вращение (с эффектом крена)
     FVisualBank: Single;         // Визуальный крен
     FVisible: Boolean;           // Флаг видимости
     FRay: TRay;                  // Луч для проверки пересечений

     // Установка 3D модели с автоматическим созданием коллайдера
     function GetModelPath: string;
     function GetRayIntersection: Integer;

     // Установка позиции с обновлением коллайдера
     procedure SetPosition(AValue: TVector3);
     // Установка масштаба с обновлением коллайдера
     procedure SetScale(AValue: Single);
     // Обновление коллайдера
    // procedure UpdateCollider;
     // Простая проверка коллизии для триггеров
     function CheckCollisionSimple(const Other: TSpaceActor): Boolean;
     function GetWorldAABB: TBoundingBox;
   public
     FSmoothForward: Single;
     FSmoothLeft: Single;
     FSmoothUp: Single;
     FSmoothPitchDown: Single;
     FSmoothRollRight: Single;
     FSmoothYawLeft: Single;
     // Входные значения управления
     InputForward: Single;
     InputLeft: Single;
     InputUp: Single;
     InputPitchDown: Single;
     InputRollRight: Single;
     InputYawLeft: Single;
     // Создание актора с привязкой к движку
     constructor Create(const AParent: TSpaceEngine); virtual;
     destructor Destroy; override;
     procedure UpdateCollider; virtual;
     // Обработка столкновения с другим актором
     procedure Collision(const Other: TSpaceActor); overload; virtual;
     // Проверка столкновений со всеми акторами
     procedure Collision; overload; virtual;
     // Помечает актор как уничтоженный
     procedure Dead; virtual;
     // Событие при столкновении (может быть переопределено)
     procedure OnCollision(const Actor: TSpaceActor); virtual;
     // Обновление состояния актора
     procedure Update(const DeltaTime: Single); virtual;
     // Отрисовка актора
     procedure Render; virtual;
     // Функция для получения общего радиуса (для broad phase)
     function GetBroadRadius: Single;
     // Получение вектора "вперед"
     function GetForward:TVector3;
     // Получение вектора "вперед" с заданной дистанцией
     function GetForward(Distance: Single): TVector3;
     // Получение вектора "назад"
     function GetBack:TVector3;
     // Получение вектора "назад" с заданной дистанцией
     function GetBack(Distance: Single): TVector3;
     // Получение вектора "вправо"
     function GetRight:TVector3;
     // Получение вектора "вправо" с заданной дистанцией
     function GetRight(Distance: Single): TVector3;
     // Получение вектора "влево"
     function GetLeft:TVector3;
     // Получение вектора "влево" с заданной дистанцией
     function GetLeft(Distance: Single): TVector3;
     // Получение вектора "вверх"
     function GetUp:TVector3;
     // Получение вектора "вверх" с заданной дистанцией
     function GetUp(Distance: Single): TVector3;
     // Получение вектора "вниз"
     function GetDown:TVector3;
     // Получение вектора "вниз" с заданной дистанцией
     function GetDown(Distance: Single): TVector3;
     // Получение вектора скорости
     function GetVelocity: TVector3;
     // Получение текущей скорости (длина вектора скорости)
     function GetSpeed: Single;
     // Преобразование точки из локальных координат в мировые
     function TransformPoint(point: TVector3): TVector3;
     // Вращение вокруг локальной оси на заданный угол
     procedure RotateLocalEuler(axis: TVector3; degrees: single);
     // Поворот к другому актору
     procedure RotationToActor(targetActor: TSpaceActor; z_axis: boolean = false; deflection: Single = 0.05);
     // Поворот к заданному вектору
     procedure RotationToVector(target: TVector3; z_axis: boolean = false; deflection: Single = 0.05);
     procedure RotateTowards(target: TVector3; maxDegreesPerSecond: Single; deltaTime: Single);

     procedure SetModelByName(const ModelPath: string; Flags: R3D_ImportFlags = 0); // manager
     procedure SetModelWithEnhancedByName(const ModelPath: string; const EnhancedModelPath: string = ''; Flags: R3D_ImportFlags = 0); // manager
     // Загрузить новую независимую копию модели из файла (без кэширования)

     procedure SetModelCopyByName(const ModelPath: string;
         Flags: R3D_ImportFlags = 0);

     procedure SetModelCopyFromMemory(const Data: Pointer;
         Size: Cardinal; const Hint: string; Flags: R3D_ImportFlags = 0);
     // property ActorModel: TR3D_Model read FModel write SetModel;

     property ModelRef: TModelRef read FModelRef; // для доступа

     property EnhancedModel: TModel read FEnhancedModel;// write FEnhancedModel;
     property EnhancedCollider: TEnhancedCollider read FEnhancedCollider write FEnhancedCollider;

     property Engine: TSpaceEngine read FEngine write FEngine;
     property Position: TVector3 read FPosition write SetPosition;
     property Projection: TVector4 read FProjection write FProjection;


     property Rotation: TQuaternion read FRotation write FRotation;
     property Velocity: TVector3 read FVelocity write FVelocity;
     property ModelTransform: TMatrix read FModelTransform write FModelTransform;
     property TrailColor: TColorB read FTrailColor write FTrailColor;
     property Capsule: TR3D_Capsule read FCapsule write FCapsule;      // Капсульный коллайдер
     property Ray: TRay read FRay write FRay;
     property AABB: TBoundingBox read FAABB; // Получаем бокс для захвата
   published
     property IsDead: Boolean read FIsDead;
     property Visible: Boolean read FVisible write FVisible;
     property Tag: Integer read FTag write FTag;
     property Scale: Single read FScale write SetScale;
     property ActorIndex: Integer read FActorIndex write FActorIndex;
     property DoCollision: Boolean read FDoCollision write FDoCollision;
     property MaxSpeed: Single read FMaxSpeed write FMaxSpeed default 20;
     property ThrottleResponse: Single read FThrottleResponse write FThrottleResponse default 10;
     property TurnResponse: Single read FTurnResponse write FTurnResponse default 10;
     property TurnRate: Single read FTurnRate write FTurnRate default 180;
     property AlignToHorizon: Boolean read FAlignToHorizon write FAlignToHorizon default True;
     property ColliderType: TColliderType read FColliderType write FColliderType default ctSphere;
     property SphereRadius: Single read FSphereRadius write FSphereRadius default 1;
     property CapsuleHeight: Single read FCapsuleHeight write FCapsuleHeight;
     property CapsuleRadius: Single read FCapsuleRadius write FCapsuleRadius;
     property ShipType: TActorType read FActorType write FActorType;
     property IsStatic: Boolean read FIsStatic write FIsStatic default False;
     property IsTrigger: Boolean read FIsTrigger write FIsTrigger default False;
     property ModelPath: string read GetModelPath;// write SetModelByName;
     property CapsuleVector: TCapsuleVector read FCapsuleVector write FCapsuleVector;
     property RayIntersection: Integer read GetRayIntersection;
   end;

implementation
 uses uSpaceShip;
// Вспомогательная функция для сравнения векторов
function Vector3Equals(v1, v2: TVector3; epsilon: Single = 0.0001): Boolean;
begin
  Result := (Abs(v1.x - v2.x) < epsilon) and
            (Abs(v1.y - v2.y) < epsilon) and
            (Abs(v1.z - v2.z) < epsilon);
end;

{ TSpaceCrosshair }
// Создание прицела с загрузкой модели из файла
constructor TSpaceCrosshair.Create(const modelFileName: PChar);
begin
  FCrosshairColor := DARKGREEN;
  if modelFileName <> nil then
    FCrosshairModel := LoadModel(modelFileName);
end;

// Уничтожение прицела с выгрузкой модели
destructor TSpaceCrosshair.Destroy;
begin
  if @FCrosshairModel <> nil then
  begin

   UnloadModel(FCrosshairModel);
    TraceLog(LOG_INFO, 'Space Engine: crosshair destroy and unload.');
  end else TraceLog(LOG_ERROR, 'Space Engine: crosshair not destroy');
  inherited Destroy;
end;

// Позиционирование прицела на акторе с заданным расстоянием
procedure TSpaceCrosshair.PositionCrosshairOnActor(const Actor: TSpaceActor; distance: Single);
var crosshairPos: TVector3;
    crosshairTransform: TMatrix;
begin
  // Вычисление позиции перед актором
  crosshairPos := Vector3Add(Vector3Scale(Actor.GetForward(), distance), Actor.Position);
  // Создание матрицы трансформации
  crosshairTransform := MatrixTranslate(crosshairPos.x, crosshairPos.y, crosshairPos.z);
  crosshairTransform := MatrixMultiply(QuaternionToMatrix(Actor.Rotation), crosshairTransform);
  FCrosshairModel.transform := crosshairTransform;
end;

// Отрисовка прицела с эффектом добавления
procedure TSpaceCrosshair.DrawCrosshair;
begin
  BeginBlendMode(BLEND_ADDITIVE);
   rlDisableDepthTest();
     DrawModel(FCrosshairModel, Vector3Zero(), 1, DARKGREEN);
   rlEnableDepthTest();
 EndBlendMode();
end;

{ TSpaceCamera }
// Создание камеры с указанием типа проекции и угла обзора
constructor TSpaceCamera.Create(isPerspective: boolean; fieldOfView: single);
begin
 // Начальные параметры камеры
  Camera.position := Vector3Create(0, 10, -10);
  Camera.target := Vector3Create(0, 0, 0);
  Camera.up := Vector3Create(0, 1, 0);
  Camera.fovy := fieldOfView;
  // Установка типа проекции
  if isPerspective then
    Camera.projection := CAMERA_PERSPECTIVE
  else
    Camera.projection := CAMERA_ORTHOGRAPHIC;
  // Инициализация сглаженных значений
  FSmoothPosition := Vector3Zero();
  FSmoothTarget := Vector3Zero();
  FSmoothUp := Vector3Zero();
end;

// Начало 3D-рендеринга
procedure TSpaceCamera.BeginDrawing;
begin
  R3D_Begin(Camera);
end;

// Завершение 3D-рендеринга
procedure TSpaceCamera.EndDrawing;
begin
  R3D_End();
end;

// Плавное следование камеры за актором
procedure TSpaceCamera.FollowActor(const Actor: TSpaceActor; deltaTime: Single);
var pos, actorForwards, target, up: TVector3;
begin
  // Позиция камеры за актором
  pos := Actor.TransformPoint(Vector3Create(0, 1, -3));
  // Направление взгляда камеры
  actorForwards := Vector3Scale(Actor.GetForward(), 25);
  target := Vector3Add(Actor.FPosition, ActorForwards);
  up := Actor.GetUp();
  // Плавное перемещение
  MoveTo(pos, target, up, deltaTime);
end;

procedure TSpaceCamera.FollowActorInDistace(const Actor: TSpaceActor;
  deltaTime: Single; Distance: Single);
var pos, actorForwards, target, up: TVector3;
begin
  // Позиция камеры за актором
  pos := Actor.TransformPoint(Vector3Create(0, 1, -3));
  // Направление взгляда камеры
  actorForwards := Vector3Scale(Actor.GetForward(), Distance);
  target := Vector3Add(Actor.FPosition, ActorForwards);
  up := Actor.GetUp();
  // Плавное перемещение
  MoveTo(pos, target, up, deltaTime);
end;

// Плавное перемещение камеры в указанную позицию
procedure TSpaceCamera.MoveTo(position_, target, up: TVector3; deltaTime: Single);
begin
  // Сглаживание движения камеры
  Camera.position := SmoothDamp(Camera.position, position_, 10, deltaTime);
  Camera.target := SmoothDamp(Camera.target, target, 5, deltaTime);
  Camera.up := SmoothDamp(Camera.up, up, 5, deltaTime);
end;

// Мгновенное установление позиции камеры
procedure TSpaceCamera.SetPosition(position_, target, up: TVector3);
begin
  Camera.position := position_;
  Camera.target := target;
  Camera.up := up;
  // Обновление сглаженных значений
  FSmoothPosition := position_;
  FSmoothTarget := target;
  FSmoothUp := up;
end;

// Получение текущей позиции камеры
function TSpaceCamera.GetPosition: TVector3;
begin
  result := Camera.position;
end;

// Получение текущей цели камеры
function TSpaceCamera.GetTarget: TVector3;
begin
  result := Camera.target;
end;

// Получение текущего вектора "вверх"
function TSpaceCamera.GetUp: TVector3;
begin
  result := Camera.up;
end;

// Получение угла обзора камеры
function TSpaceCamera.GetFovy: Single;
begin
  result := Camera.fovy;
end;

{ TSpaceEngine }
// Получение количества акторов в движке
function TSpaceEngine.GetCount: Integer;
begin
  if FActorList <> nil then Result := FActorList.Count
  else Result := 0;
end;

// Получение актора по индексу
function TSpaceEngine.GetModelActor(const Index: Integer): TSpaceActor;
begin
  if (FActorList <> nil) and (Index >= 0) and (Index < FActorList.Count) then
    Result := TSpaceActor(FActorList[Index])
  else
    Result := nil;
end;

// Создание движка с инициализацией компонентов
constructor TSpaceEngine.Create;
begin
  // Создаем менеджер моделей
  FModelManager := TModelManager.Create;
  GlobalModelManager := FModelManager;
  FActorList := TList.Create;
  FDeadActorList := TList.Create;
  FSpaceDust := TSpaceDust.Create(50, 500); // Космическая пыль
  CrosshairNear := TSpaceCrosshair.Create(nil); // Ближний прицел
  CrosshairFar := TSpaceCrosshair.Create(nil);  // Дальний прицел
  FMouseForFly := False; // Управление мышью по умолчанию выключено
end;

// Уничтожение движка с очисткой ресурсов
destructor TSpaceEngine.Destroy;
var i: integer;
begin
  // Помечаем все акторы как уничтоженные
  for i := 0 to FActorList.Count - 1 do
  begin
    TSpaceActor(FActorList.Items[i]).Dead;
  end;
  // Очищаем список уничтоженных акторов
  ClearDeadActor;
  // Освобождаем списки
  FActorList.Free;
  FDeadActorList.Free;

  // Освобождаем менеджер моделей
  FModelManager.Free;
  GlobalModelManager := nil;

  // Закрываем R3D
  //R3D_Close;

  TraceLog(LOG_Info,PChar('Space Engine: Engine Destroy'));
  inherited Destroy;
end;

// Добавление актора в движок с сортировкой
procedure TSpaceEngine.Add(const ModelActor: TSpaceActor);
var L, H, I: Integer;
begin
  // Бинарный поиск места для вставки
  L := 0;
  H := FActorList.Count - 1;
  while (L <= H) do
  begin
    I := (L + H) div 2;
    L := I + 1
  end;
  FActorList.Insert(L, ModelActor);
end;

// Удаление актора из движка
procedure TSpaceEngine.Remove(const ModelActor: TSpaceActor);
begin
  FActorList.Remove(ModelActor);
end;

// Перемещение актора в другой движок
procedure TSpaceEngine.Change(ModelActor: TSpaceActor; Dest: TSpaceEngine);
begin
  Dest.Add(ModelActor);
  ModelActor.Engine := Dest;
  FActorList.Remove(ModelActor);
end;

// Обновление состояния движка
procedure TSpaceEngine.Update(DeltaTime: Single; DustViewPosition: TVector3);
var i: Integer;
begin
  // Обновляем позиции космической пыли
  FSpaceDust.UpdateViewPosition(DustViewPosition);
  // Обновляем все акторы
  for i := 0 to FActorList.Count - 1 do
  begin
    TSpaceActor(FActorList.Items[i]).Update(DeltaTime);
  end;
end;

// Отрисовка сцены
procedure TSpaceEngine.Render(Camera: TSpaceCamera; ShowDebugAxes,
  ShowDebugRay: Boolean; DustVelocity: TVector3; DustDrawDots: boolean);
var i: Integer;
    actor: TSpaceActor;
    transform: TMatrix;
begin
  // Отрисовка всех акторов
  Camera.BeginDrawing;
    for i := 0 to FActorList.Count - 1 do
      TSpaceActor(FActorList.Items[i]).Render();
  Camera.EndDrawing;

  // Отрисовка космической пыли и прицелов
  BeginMode3D(Camera.Camera);
  //if DustDrawDots then
    FSpaceDust.Draw(Camera.GetPosition(), DustVelocity, DustDrawDots);

  CrosshairNear.DrawCrosshair();
  CrosshairFar.DrawCrosshair();

  // Отладочная информация (оси и коллайдеры)
  if ShowDebugAxes then
  begin
    BeginBlendMode(BLEND_ADDITIVE);
    DrawGrid(10, 1.0);  // Отрисовка сетки

    for i := 0 to FActorList.Count - 1 do
    begin
      actor := TSpaceActor(FActorList.Items[i]);

      // Оси объекта (вперед, влево, вверх)
      DrawLine3D(actor.Position, Vector3Add(actor.Position, actor.GetForward), ColorCreate(0, 0, 255, 255));
      DrawLine3D(actor.Position, Vector3Add(actor.Position, actor.GetLeft), ColorCreate(255, 0, 0, 255));
      DrawLine3D(actor.Position, Vector3Add(actor.Position, actor.GetUp), ColorCreate(0, 255, 0, 255));
      DrawBoundingBox(actor.AABB, RED);
      // Отрисовка коллайдеров
      case actor.FColliderType of
        ctSphere:
        begin
          // Отрисовка сетки сферы
          DrawSphereWires(actor.Position, actor.FSphereRadius, 32, 32, SKYBLUE);
        end;
        ctCapsule:
        begin
          // Отрисовка капсулы
          with actor.FCapsule do
          begin
            DrawCapsuleWires(start, end_, radius, 16, 6, SKYBLUE);
          end;
        end;
        ctMesh:
        begin
          if actor.FEnhancedCollider.isValid then
          begin
            // Отрисовка проволочной модели для отладки коллайдера
              if actor.FEnhancedModel.meshCount > 0 then
              begin
                // Используем трансформацию актора
                transform := MatrixTranslate(actor.Position.x, actor.Position.y, actor.Position.z);
                transform := MatrixMultiply(QuaternionToMatrix(actor.Rotation), transform);
                transform := MatrixMultiply(MatrixScale(actor.Scale, actor.Scale, actor.Scale), transform);
                actor.FEnhancedModel.transform := transform;
                // Отрисовка проволочной модели
                DrawModelWires(actor.FEnhancedModel, Vector3Zero(), 1.0, RED);
              end;
          end;
        end;
      end;

      // Отладочная отрисовка мешей R3D
      {if @actor.FModel <> nil then
      begin
        // Отрисовка bounding box модели
        with actor.FModel.aabb do
        begin
        {  DrawBoundingBox(BoundingBoxCreate(
            Vector3Add(actor.Position,min),
            Vector3Add(actor.Position,max) ), RED); }
        end;
      end;  }

      if ShowDebugRay then
      begin
       // DrawRay(actor.Ray, RED);
      end;




    end;
    EndBlendMode();
  end;
  EndMode3D;
end;

// Проверка столкновений между всеми акторами
{procedure TSpaceEngine.Collision;
var
  i, j: Integer;
begin
  // Проверяем все пары акторов
  for i := 0 to FActorList.Count - 1 do
  begin
    for j := i + 1 to FActorList.Count - 1 do
    begin
      // Проверяем только акторы с включенной коллизией
      if (TSpaceActor(FActorList.Items[i]).DoCollision) and
         (TSpaceActor(FActorList.Items[j]).DoCollision) then
        TSpaceActor(FActorList.Items[i]).Collision(TSpaceActor(FActorList.Items[j]));
    end;
  end;
end;}
// Проверка столкновений между всеми акторами (улучшенная версия)
{procedure TSpaceEngine.Collision;
var
  i, j: Integer;
  actor1, actor2: TSpaceActor;
  deltaPos: TVector3;
  minDistSqr, distSqr: Single;
  useBoundingSphere: Boolean;
  actor1Radius, actor2Radius: Single;
begin
  for i := 0 to FActorList.Count - 2 do
  begin
    actor1 := TSpaceActor(FActorList[i]);
    if actor1.IsDead or not actor1.DoCollision then Continue;

    for j := i + 1 to FActorList.Count - 1 do
    begin
      actor2 := TSpaceActor(FActorList[j]);
      if actor2.IsDead or not actor2.DoCollision then Continue;

      // ========== БЫСТРАЯ ПРОВЕРКА ПО СФЕРАМ ==========
      // Вычисляем радиус bounding sphere в зависимости от типа коллайдера
      useBoundingSphere := True;

      case actor1.ColliderType of
        ctSphere: actor1Radius := actor1.SphereRadius * actor1.Scale;
        ctCapsule: actor1Radius := actor1.CapsuleRadius * actor1.Scale + actor1.CapsuleHeight * actor1.Scale * 0.5;
        ctMesh:
          if actor1.EnhancedCollider.isValid then
            actor1Radius := actor1.EnhancedCollider.radius * actor1.Scale
          else
            useBoundingSphere := False;
      end;

      case actor2.ColliderType of
        ctSphere: actor2Radius := actor2.SphereRadius * actor2.Scale;
        ctCapsule: actor2Radius := actor2.CapsuleRadius * actor2.Scale + actor2.CapsuleHeight * actor2.Scale * 0.5;
        ctMesh:
          if actor2.EnhancedCollider.isValid then
            actor2Radius := actor2.EnhancedCollider.radius * actor2.Scale
          else
            useBoundingSphere := False;
      end;

      // Если оба коллайдера имеют bounding sphere - используем быструю проверку
      if useBoundingSphere then
      begin
        deltaPos := Vector3Subtract(actor1.Position, actor2.Position);
        minDistSqr := Sqr(actor1Radius + actor2Radius + 0.5); // Добавляем небольшой запас
        distSqr := Vector3DotProduct(deltaPos, deltaPos); // Более эффективно, чем покомпонентно

        // Если сферы не пересекаются - пропускаем детальную проверку
        if distSqr > minDistSqr then
          Continue;
      end;

      // ========== ДЕТАЛЬНАЯ ПРОВЕРКА КОЛЛИЗИИ ==========
      // Вызываем Collision у actor1, который сам определит тип коллизии
      actor1.Collision(actor2);
    end;
  end;
end; }
procedure TSpaceEngine.Collision;
var
  i, j: Integer;
  actor1, actor2: TSpaceActor;
  distSq, minDistSq: Single;
  radius1, radius2: Single;
begin
  // Шаг 1: Собираем потенциальные пары через пространственное хэширование
  for i := 0 to FActorList.Count - 2 do
  begin
    actor1 := TSpaceActor(FActorList[i]);
    if actor1.IsDead or not actor1.DoCollision then Continue;

    radius1 := actor1.GetBroadRadius;

    for j := i + 1 to FActorList.Count - 1 do
    begin
      actor2 := TSpaceActor(FActorList[j]);
      if actor2.IsDead or not actor2.DoCollision then Continue;

      radius2 := actor2.GetBroadRadius;
      minDistSq := Sqr(radius1 + radius2);
      distSq := Vector3DistanceSqr(actor1.Position, actor2.Position);

      // Только если потенциально могут столкнуться
      if distSq <= minDistSq then
        actor1.Collision(actor2);
    end;
  end;
end;
{
 procedure TSpaceEngine.Collision;
var
  i, j: Integer;
  actor1, actor2: TSpaceActor;
begin
  for i := 0 to FActorList.Count - 2 do
  begin
    actor1 := TSpaceActor(FActorList[i]);
    if actor1.IsDead or not actor1.DoCollision then Continue;

    for j := i + 1 to FActorList.Count - 1 do
    begin
      actor2 := TSpaceActor(FActorList[j]);
      if actor2.IsDead or not actor2.DoCollision then Continue;



      actor1.Collision(actor2);  // Этого достаточно, внутри будет вызван actor2.OnCollision
    end;
  end;
end;
}
// Очистка всех акторов
procedure TSpaceEngine.Clear;
begin
  while Count > 0 do
  begin
    Items[Count - 1].Free;
  end;
end;

// Очистка уничтоженных акторов
procedure TSpaceEngine.ClearDeadActor;
begin
  while FDeadActorList.Count -1 >= 0 do
  begin
    TSpaceActor(FDeadActorList.Items[FDeadActorList.Count - 1]).Free;
  end;
end;

procedure TSpaceEngine.ApplyInputToShip(Ship: TSpaceActor; Step: Single);
var
  triggerRight, triggerLeft: Single;
  mousePos, screenCenter: TVector2;
  mouseSensitivity, deadZone, distFromCenter: Single;
  gamepadLeftX, gamepadLeftY, gamepadRightX, gamepadRightY: Single;
  gamepadLeftTrigger, gamepadRightTrigger: Single;
const
  GAMEPAD_DEADZONE = 0.15;  // Мертвая зона для стиков (15%)
begin
  if Ship.IsDead then exit;

  mouseSensitivity := 0.5;
  deadZone := 0.2;

  // --- Чтение значений с геймпада с применением мертвой зоны ---
  if IsGamepadAvailable(0) then
  begin
    gamepadLeftX := GetGamepadAxisMovement(0, GAMEPAD_AXIS_LEFT_X);
    gamepadLeftY := GetGamepadAxisMovement(0, GAMEPAD_AXIS_LEFT_Y);
    gamepadRightX := GetGamepadAxisMovement(0, GAMEPAD_AXIS_RIGHT_X);
    gamepadRightY := GetGamepadAxisMovement(0, GAMEPAD_AXIS_RIGHT_Y);
    gamepadLeftTrigger := GetGamepadAxisMovement(0, GAMEPAD_AXIS_LEFT_TRIGGER);
    gamepadRightTrigger := GetGamepadAxisMovement(0, GAMEPAD_AXIS_RIGHT_TRIGGER);

    // Применяем мертвую зону к стикам
    if Abs(gamepadLeftX) < GAMEPAD_DEADZONE then gamepadLeftX := 0;
    if Abs(gamepadLeftY) < GAMEPAD_DEADZONE then gamepadLeftY := 0;
    if Abs(gamepadRightX) < GAMEPAD_DEADZONE then gamepadRightX := 0;
    if Abs(gamepadRightY) < GAMEPAD_DEADZONE then gamepadRightY := 0;

    // Триггеры обычно от -1 до 1, но чаще от 0 до 1
    // Для PS3: триггеры от -1 (не нажат) до 1 (нажат полностью)
    // Для Xbox: триггеры от 0 (не нажат) до 1 (нажат полностью)
    if gamepadLeftTrigger < 0 then gamepadLeftTrigger := 0;
    if gamepadRightTrigger < 0 then gamepadRightTrigger := 0;
  end
  else
  begin
    // Если геймпад не подключен, обнуляем все значения
    gamepadLeftX := 0; gamepadLeftY := 0;
    gamepadRightX := 0; gamepadRightY := 0;
    gamepadLeftTrigger := 0; gamepadRightTrigger := 0;
  end;

  // --- Управление движением (левый стик) ---
  // Вперед/назад (Y ось - вверх/вниз на стике)
  Ship.InputForward := 0;
  if (IsKeyDown(KEY_W)) then Ship.InputForward += Step;
  if (IsKeyDown(KEY_S)) then Ship.InputForward -= Step;
  Ship.InputForward := Ship.InputForward - gamepadLeftY;  // Вычитаем, так как вверх стика = -1
  Ship.InputForward := Clamp(Ship.InputForward, -Step, Step);

  // Влево/вправо (страфинг) - X ось
  Ship.InputLeft := 0;
  if (IsKeyDown(KEY_D)) then Ship.InputLeft -= Step;
  if (IsKeyDown(KEY_A)) then Ship.InputLeft += Step;
  Ship.InputLeft := Ship.InputLeft - gamepadLeftX;
  Ship.InputLeft := Clamp(Ship.InputLeft, -Step, Step);

  // Вверх/вниз (вертикальный страфинг) - триггеры и клавиши
  Ship.InputUp := 0;
  if (IsKeyDown(KEY_SPACE)) then Ship.InputUp += Step;
  if (IsKeyDown(KEY_LEFT_CONTROL)) then Ship.InputUp -= Step;

  // Триггеры для вертикального движения
  Ship.InputUp := Ship.InputUp + gamepadRightTrigger * Step;   // Правый триггер - вверх
  Ship.InputUp := Ship.InputUp - gamepadLeftTrigger * Step;    // Левый триггер - вниз
  Ship.InputUp := Clamp(Ship.InputUp, -Step, Step);

  // --- Управление поворотом (правый стик) ---
  // Рыскание (Yaw) - правый стик X
  Ship.InputYawLeft := 0;
  if (IsKeyDown(KEY_RIGHT)) then Ship.InputYawLeft -= Step;
  if (IsKeyDown(KEY_LEFT)) then Ship.InputYawLeft += Step;
  Ship.InputYawLeft := Ship.InputYawLeft - gamepadRightX;
  Ship.InputYawLeft := Clamp(Ship.InputYawLeft, -Step, Step);

  // Тангаж (Pitch) - правый стик Y
  Ship.InputPitchDown := 0;
  if (IsKeyDown(KEY_UP)) then Ship.InputPitchDown += Step;
  if (IsKeyDown(KEY_DOWN)) then Ship.InputPitchDown -= Step;
  Ship.InputPitchDown := Ship.InputPitchDown + gamepadRightY;
  Ship.InputPitchDown := Clamp(Ship.InputPitchDown, -Step, Step);

  // Крен (Roll) - бамперы или клавиши
  Ship.InputRollRight := 0;
  if (IsKeyDown(KEY_Q)) then Ship.InputRollRight -= Step;
  if (IsKeyDown(KEY_E)) then Ship.InputRollRight += Step;

  // Бамперы для крена
  if IsGamepadButtonDown(0, GAMEPAD_BUTTON_LEFT_TRIGGER_1) then
    Ship.InputRollRight -= Step;
  if IsGamepadButtonDown(0, GAMEPAD_BUTTON_RIGHT_TRIGGER_1) then
    Ship.InputRollRight += Step;

  // --- Стрельба ---
  if (IsKeyDown(KEY_LEFT_SHIFT)) or IsMouseButtonDown(MOUSE_BUTTON_LEFT) or
     IsGamepadButtonDown(0, GAMEPAD_BUTTON_RIGHT_FACE_DOWN) then// or  // Кнопка A (Xbox) / X (PS)
    { (gamepadRightTrigger > 0.5) then  // Или правый триггер для стрельбы  }
  begin
    if (Ship is TSpaceShip) then
      (Ship as TSpaceShip).HandleShooting(GetFrameTime);
  end;

  // --- Управление мышью (если включено) ---
  if FMouseForFly then
  begin
    screenCenter := Vector2Create(GetScreenWidth/2, GetScreenHeight/2);
    mousePos := GetMousePosition();

    if FMouseXInversion then
    begin
      Ship.InputYawLeft := (screenCenter.x - mousePos.x) / (GetScreenWidth/2);
      Ship.InputPitchDown := (screenCenter.y - mousePos.y) / (GetScreenHeight/2);
    end
    else
    begin
      Ship.InputYawLeft := (screenCenter.x - mousePos.x) / (GetScreenWidth/2);
      Ship.InputPitchDown := (screenCenter.y + mousePos.y) / (GetScreenHeight/2);
    end;

    distFromCenter := Vector2Length(Vector2Create(Ship.InputYawLeft, Ship.InputPitchDown));
    if distFromCenter < deadZone then
    begin
      Ship.InputYawLeft := 0;
      Ship.InputPitchDown := 0;
    end
    else
    begin
      Ship.InputYawLeft := Ship.InputYawLeft * mouseSensitivity;
      Ship.InputPitchDown := Ship.InputPitchDown * mouseSensitivity;
    end;
  end;

  // Отладка - можно раскомментировать для проверки значений
  {
  if IsGamepadAvailable(0) then
  begin
    DrawText(TextFormat('Left X: %.02f', gamepadLeftX), 10, 50, 10, BLACK);
    DrawText(TextFormat('Left Y: %.02f', gamepadLeftY), 10, 70, 10, BLACK);
    DrawText(TextFormat('Right X: %.02f', gamepadRightX), 10, 90, 10, BLACK);
    DrawText(TextFormat('Right Y: %.02f', gamepadRightY), 10, 110, 10, BLACK);
    DrawText(TextFormat('InputForward: %.02f', Ship.InputForward), 10, 130, 10, BLACK);
  end;
  }
end;


{ TSpaceActor }
{
procedure TSpaceActor.UpdateCollider;
var
  upVec: TVector3;
  capsuleHeightV: Single;
  transform : TMatrix;
begin
  case FColliderType of
    ctSphere:
      // Ничего не делаем
      begin end;
    ctCapsule:
    begin
      capsuleHeightV := FCapsuleHeight * 0.5;
      if FCapsuleVector = cvForward then
      upVec := GetForward else  upVec := GetUp;


      FCapsule.start := Vector3Add(FPosition, Vector3Scale(upVec, -capsuleHeightV));
      FCapsule.end_ := Vector3Add(FPosition, Vector3Scale(upVec, capsuleHeightV));
      FCapsule.radius := FCapsuleRadius * FScale;
    end;

    ctMesh:
    begin
      // Для меша используем EnhancedCollider
      if FEnhancedCollider.isValid then
      begin
        // Обновляем трансформацию

        transform := MatrixMultiply(
          QuaternionToMatrix(FRotation),
          MatrixTranslate(FPosition.x, FPosition.y, FPosition.z)
        );
        transform := MatrixMultiply(MatrixScale(FScale, FScale, FScale), transform);
        FModelTransform :=  transform;
      end;
    end;
  end;
end;}

// Улучшенный UpdateCollider
procedure TSpaceActor.UpdateCollider;
var
  upVec: TVector3;
  halfHeight: Single;
begin
  case FColliderType of
    ctSphere:
      begin
        // Создаём капсулу из сферы для единообразия
        FCapsule.start := FPosition;
        FCapsule.end_ := FPosition;
        FCapsule.radius := FSphereRadius * FScale;
      end;

    ctCapsule:
      begin
        halfHeight := FCapsuleHeight * FScale * 0.5;
        if FCapsuleVector = cvForward then
          upVec := GetForward
        else
          upVec := GetUp;

        FCapsule.start := Vector3Add(FPosition, Vector3Scale(upVec, -halfHeight));
        FCapsule.end_ := Vector3Add(FPosition, Vector3Scale(upVec, halfHeight));
        FCapsule.radius := FCapsuleRadius * FScale;
      end;

    ctMesh:
      begin
        if FEnhancedCollider.isValid then
        begin
          // Только обновляем трансформацию, не пересоздаём коллайдер
          FModelTransform := MatrixMultiply(
            QuaternionToMatrix(FRotation),
            MatrixTranslate(FPosition.x, FPosition.y, FPosition.z)
          );
          FModelTransform := MatrixMultiply(
            MatrixScale(FScale, FScale, FScale),
            FModelTransform
          );
        end;
      end;
  end;

  // Обновляем AABB для быстрых проверок
  FAABB := GetWorldAABB;
end;



function TSpaceActor.GetModelPath: string;
begin
    Result := FModelPath;
end;

function TSpaceActor.GetRayIntersection: Integer;
var
  i: Integer;
  HitRay: TRayCollision;
  closestHit: Single;
  closestIndex: Integer;
begin
  result := -1;
  closestHit := MaxSingle; // Бесконечность
  closestIndex := -1;

  // Обновляем луч перед проверкой
  FRay.direction := GetForward;
  FRay.position := Position;

  // Если луч не валидный (нулевая длина) - выходим
  if Vector3Length(FRay.direction) < 0.001 then
    Exit;

  for i := 0 to Engine.Count - 1 do
  begin
    // Пропускаем самого себя
    if Engine.Items[i] = Self then
      Continue;

    // Проверяем пересечение с AABB актора
    HitRay := GetRayCollisionBox(FRay, Engine.Items[i].AABB);

    // Если есть пересечение и оно ближе текущего ближайшего
    if HitRay.hit and (HitRay.distance > 0) and (HitRay.distance < closestHit) then
    begin
      closestHit := HitRay.distance;
      closestIndex := i;
    end;
  end;

  // Возвращаем индекс ближайшего пересечения
  result := closestIndex;
end;

// Установка позиции актора с обновлением коллайдера
procedure TSpaceActor.SetPosition(AValue: TVector3);
begin
  FPosition := AValue;
  UpdateCollider;
end;

// Установка масштаба с обновлением коллайдера
procedure TSpaceActor.SetScale(AValue: Single);
begin
  if FScale = AValue then Exit;
  FScale := AValue;
  UpdateCollider;
end;

// Простая проверка коллизии для триггеров
function TSpaceActor.CheckCollisionSimple(const Other: TSpaceActor): Boolean;
begin
  Result := False;

  case Self.FColliderType of
    ctSphere:
    begin
      case Other.FColliderType of
        ctSphere:
          Result := R3D_CheckCollisionCapsuleSphere(
            Other.FCapsule, Self.FPosition, Self.FSphereRadius);
        ctCapsule:
          Result := R3D_CheckCollisionCapsuleSphere(
            Other.FCapsule, Self.FPosition, Self.FSphereRadius);
        ctMesh:
          if Other.FEnhancedCollider.isValid then
            Result := R3D_CheckCollisionCapsuleMesh(
              Self.FCapsule, Other.FEnhancedCollider.meshData, Other.FModelTransform);
      end;
    end;

    ctCapsule:
    begin
      case Other.FColliderType of
        ctSphere:
          Result := R3D_CheckCollisionCapsuleSphere(
            Self.FCapsule, Other.FPosition, Other.FSphereRadius);
        ctCapsule:
          Result := R3D_CheckCollisionCapsules(Self.FCapsule, Other.FCapsule);
        ctMesh:
          if Other.FEnhancedCollider.isValid then
            Result := R3D_CheckCollisionCapsuleMesh(
              Self.FCapsule, Other.FEnhancedCollider.meshData, Other.FModelTransform);
      end;
    end;

    ctMesh:
    begin
      if not Self.FEnhancedCollider.isValid then Exit;

      case Other.FColliderType of
        ctSphere:
          Result := R3D_CheckCollisionCapsuleMesh(
            Other.FCapsule, Self.FEnhancedCollider.meshData, Self.FModelTransform);
        ctCapsule:
          Result := R3D_CheckCollisionCapsuleMesh(
            Other.FCapsule, Self.FEnhancedCollider.meshData, Self.FModelTransform);
      end;
    end;
  end;
end;

function TSpaceActor.GetWorldAABB: TBoundingBox;
var
  Model: PR3D_Model;
  corners: array[0..7] of TVector3;
  i: Integer;
  minVec, maxVec: TVector3;
begin
  if Assigned(GlobalModelManager) then
    Model := GlobalModelManager.GetModel(FModelRef)
  else
    Model := nil;

  if (Model = nil) or (Model^.meshCount = 0) then
  begin
    Result.min := Vector3Zero();
    Result.max := Vector3Zero();
    Exit;
  end;

  // Получаем 8 углов локального AABB модели
  corners[0] := Vector3Create(Model^.aabb.min.x, Model^.aabb.min.y, Model^.aabb.min.z);
  corners[1] := Vector3Create(Model^.aabb.max.x, Model^.aabb.min.y, Model^.aabb.min.z);
  corners[2] := Vector3Create(Model^.aabb.min.x, Model^.aabb.max.y, Model^.aabb.min.z);
  corners[3] := Vector3Create(Model^.aabb.max.x, Model^.aabb.max.y, Model^.aabb.min.z);
  corners[4] := Vector3Create(Model^.aabb.min.x, Model^.aabb.min.y, Model^.aabb.max.z);
  corners[5] := Vector3Create(Model^.aabb.max.x, Model^.aabb.min.y, Model^.aabb.max.z);
  corners[6] := Vector3Create(Model^.aabb.min.x, Model^.aabb.max.y, Model^.aabb.max.z);
  corners[7] := Vector3Create(Model^.aabb.max.x, Model^.aabb.max.y, Model^.aabb.max.z);

  // Трансформируем каждый угол с помощью матрицы трансформации
  minVec := Vector3Create( Infinity,  Infinity,  Infinity);
  maxVec := Vector3Create(-Infinity, -Infinity, -Infinity);

  for i := 0 to 7 do
  begin
    corners[i] := Vector3Transform(corners[i], FModelTransform);

    minVec.x := fMinf(minVec.x, corners[i].x);
    minVec.y := fMinf(minVec.y, corners[i].y);
    minVec.z := fMinf(minVec.z, corners[i].z);

    maxVec.x := fMaxf(maxVec.x, corners[i].x);
    maxVec.y := fMaxf(maxVec.y, corners[i].y);
    maxVec.z := fMaxf(maxVec.z, corners[i].z);
  end;

  Result.min := minVec;
  Result.max := maxVec;
end;

// Создание актора с привязкой к движку
constructor TSpaceActor.Create(const AParent: TSpaceEngine);
begin

  FEngine := AParent;
  FIsDead := False;
  FVisible := True;
  FTag := 0;
  // Инициализация позиции, скорости и вращения
  FPosition := Vector3Zero();
  FVelocity := Vector3Zero();
  FRotation := QuaternionIdentity();
  FModelTransform := MatrixIdentity();
  FScale := 1.0;
  // Настройки управления по умолчанию
  FThrottleResponse := 10;
  TurnRate := 180;
  TurnResponse := 10;
  FMaxSpeed := 20.0;
  FCurrentSpeed := 0.0;
  FLastCollisionTime := 0.0;
  FAlignToHorizon := True;
  FSphereRadius := 1.0;
  FColliderType := ctSphere;
  FIsStatic := False;
  FIsTrigger := False;

  // R3D_SetDefaultMaterial(FCustomModelMaterial);
    // Инициализация дескриптора модели
  FModelRef.Handle := -1;
  // Инициализация параметров капсулы
  FCapsuleHeight := 0.0;       // Высота по умолчанию
  FCapsuleRadius := 0.0;       // Радиус по умолчанию
  FCapsuleVector := cvForward;
  // Инициализация капсулы
//  FCapsule.start := Vector3Zero();
//  FCapsule.end_ := Vector3Create(0, FCapsuleHeight, 0);
 // FCapsule.radius := FCapsuleRadius;

  // Инициализация улучшенного коллайдера
  FEnhancedCollider.isValid := False;

  // Добавление актора в движок
  Engine.Add(Self);
  FActorIndex := Engine.GetCount();
end;

// Уничтожение актора
destructor TSpaceActor.Destroy;
begin
  Engine.Remove(Self);
  Engine.FDeadActorList.Remove(Self);

  // Освобождаем модель через менеджер
  if (FModelRef.Handle >= 0) and Assigned(GlobalModelManager) then
    GlobalModelManager.ReleaseModel(FModelRef);

  inherited Destroy;
end;

// Обработка столкновения с другим актором
{
IsStatic = True, IsTrigger = False - неподвижное физическое препятствие
IsStatic = True, IsTrigger = True - неподвижная триггер зона (проходимая)
IsStatic = False, IsTrigger = False - движущийся физический объект
IsStatic = False, IsTrigger = True - движущийся триггер (редкий случай)
}
// ========== ПЕРЕПИСАННЫЙ МЕТОД КОЛЛИЗИИ В TSpaceActor ==========

// Проверка коллизии с другим актором (улучшенная версия)
procedure TSpaceActor.Collision(const Other: TSpaceActor);
var
  penetration: TR3D_Penetration;
  correction, movement, originalMovement, correctedMovement: TVector3;
  collisionNormal, relativeVelocity: TVector3;
  impactForce: Single;
  deltaTime: Single;
const
  Elasticity = 0.1;
  MinImpactForce = 0.05;
  PenetrationCorrectionFactor = 0.8;
begin
  // Обновляем коллайдеры
  UpdateCollider;
  Other.UpdateCollider;

  deltaTime := GetFrameTime;
  if deltaTime <= 0.001 then Exit;

  // Если хотя бы один объект - триггер, обрабатываем только события, без физики
  if Self.FIsTrigger or Other.FIsTrigger then
  begin
    if CheckCollisionSimple(Other) then
    begin
      Self.OnCollision(Other);
      Other.OnCollision(Self);
    end;
    Exit;
  end;

  // ========== ОБРАБОТКА КОЛЛИЗИЙ ПО ТИПАМ ==========

  // СЛУЧАЙ 1: МЕШ-КАПСУЛА (улучшенная версия с BVH)
  if (Self.FColliderType = ctMesh) and (Other.FColliderType = ctCapsule) then
  begin
    if Self.FEnhancedCollider.isValid then
    begin
      movement := Vector3Scale(Other.FVelocity, deltaTime);
      originalMovement := movement;

      // Используем улучшенную проверку коллизии с BVH
      correctedMovement := EnhancedCollisionCheck(
        Other.FCapsule,
        movement,
        Self.FEnhancedCollider,
        Self.FModelTransform
      );

      // Если было столкновение
      if not Vector3Equals(correctedMovement, originalMovement, 0.001) then
      begin
        // Корректируем позицию и скорость другого объекта
        Other.FPosition := Vector3Add(Other.FPosition, correctedMovement);
        Other.FVelocity := Vector3Scale(correctedMovement, 0.2 / deltaTime);
       // Other.FPosition := Vector3Transform(Vector3Zero, Other.FModelTransform);
        Other.UpdateCollider;

        // Вычисляем нормаль коллизии для событий
        if Vector3Length(originalMovement) > 0.001 then
          collisionNormal := Vector3Normalize(Vector3Subtract(originalMovement, correctedMovement))
        else
          collisionNormal := Vector3Create(0, 1, 0);

        // Вызываем события
        Self.OnCollision(Other);
        Other.OnCollision(Self);
      end;
    end;
    Exit;
  end;

  // СЛУЧАЙ 2: КАПСУЛА-МЕШ (улучшенная версия с BVH)
  if (Self.FColliderType = ctCapsule) and (Other.FColliderType = ctMesh) then
  begin
    if Other.FEnhancedCollider.isValid then
    begin
      movement := Vector3Scale(Self.FVelocity, deltaTime);
      originalMovement := movement;

      // Используем улучшенную проверку коллизии с BVH
      correctedMovement := EnhancedCollisionCheck(
        Self.FCapsule,
        movement,
        Other.FEnhancedCollider,
        Other.FModelTransform
      );

      // Если было столкновение
      if not Vector3Equals(correctedMovement, originalMovement, 0.001) then
      begin
        // Корректируем позицию и скорость
        Self.FPosition := Vector3Add(Self.FPosition, correctedMovement);
        Self.FVelocity := Vector3Scale(correctedMovement, 0.2 / deltaTime);
       // Self.FPosition := Vector3Transform(Vector3Zero, Self.FModelTransform);
        Self.UpdateCollider;

        // Вычисляем нормаль коллизии
        if Vector3Length(originalMovement) > 0.001 then
          collisionNormal := Vector3Normalize(Vector3Subtract(originalMovement, correctedMovement))
        else
          collisionNormal := Vector3Create(0, 1, 0);

        // Вызываем события
        Self.OnCollision(Other);
        Other.OnCollision(Self);
      end;
    end;
    Exit;
  end;

  // СЛУЧАЙ 3: КАПСУЛА-КАПСУЛА
  if (Self.FColliderType = ctCapsule) and (Other.FColliderType = ctCapsule) then
  begin
    if R3D_CheckCollisionCapsules(Self.FCapsule, Other.FCapsule) then
    begin
      penetration := R3D_CheckPenetrationCapsules(Self.FCapsule, Other.FCapsule);

      if penetration.collides then
      begin
        // Применяем корректировку позиций
        if not Self.FIsStatic then
        begin
          correction := Vector3Scale(penetration.normal, penetration.depth * PenetrationCorrectionFactor);
          Self.FPosition := Vector3Add(Self.FPosition, correction);
          Self.UpdateCollider;
        end;

        if not Other.FIsStatic then
        begin
          correction := Vector3Scale(penetration.normal, -penetration.depth * PenetrationCorrectionFactor);
          Other.FPosition := Vector3Add(Other.FPosition, correction);
          Other.UpdateCollider;
        end;

        // Вычисляем силу удара
        collisionNormal := penetration.normal;
        relativeVelocity := Vector3Subtract(Self.FVelocity, Other.FVelocity);
        impactForce := Vector3DotProduct(relativeVelocity, collisionNormal);

        // Обработка удара (изменение скорости)
        if impactForce > MinImpactForce then
        begin
          if not Self.FIsStatic then
            Self.FVelocity := Vector3Add(Self.FVelocity,
              Vector3Scale(collisionNormal, impactForce * Elasticity));

          if not Other.FIsStatic then
            Other.FVelocity := Vector3Subtract(Other.FVelocity,
              Vector3Scale(collisionNormal, impactForce * Elasticity));
        end;

        // Вызываем события
        Self.OnCollision(Other);
        Other.OnCollision(Self);
      end;
    end;
    Exit;
  end;

  // СЛУЧАЙ 4: СФЕРА-СФЕРА
  if (Self.FColliderType = ctSphere) and (Other.FColliderType = ctSphere) then
  begin
    if R3D_CheckCollisionCapsuleSphere(Other.FCapsule, Self.FPosition, Self.FSphereRadius) then
    begin
      penetration := R3D_CheckPenetrationCapsuleSphere(
        Other.FCapsule,
        Self.FPosition,
        Self.FSphereRadius
      );

      if penetration.collides then
      begin
        // Применяем корректировку
        if not Self.FIsStatic then
        begin
          correction := Vector3Scale(penetration.normal, penetration.depth * PenetrationCorrectionFactor);
          Self.FPosition := Vector3Add(Self.FPosition, correction);
          Self.UpdateCollider;
        end;

        if not Other.FIsStatic then
        begin
          correction := Vector3Scale(penetration.normal, -penetration.depth * PenetrationCorrectionFactor);
          Other.FPosition := Vector3Add(Other.FPosition, correction);
          Other.UpdateCollider;
        end;

        // Вычисляем силу удара
        collisionNormal := penetration.normal;
        relativeVelocity := Vector3Subtract(Self.FVelocity, Other.FVelocity);
        impactForce := Vector3DotProduct(relativeVelocity, collisionNormal);

        // Обработка удара
        if impactForce > MinImpactForce then
        begin
          if not Self.FIsStatic then
            Self.FVelocity := Vector3Add(Self.FVelocity,
              Vector3Scale(collisionNormal, impactForce * Elasticity));

          if not Other.FIsStatic then
            Other.FVelocity := Vector3Subtract(Other.FVelocity,
              Vector3Scale(collisionNormal, impactForce * Elasticity));
        end;

        Self.OnCollision(Other);
        Other.OnCollision(Self);
      end;
    end;
    Exit;
  end;

  // СЛУЧАЙ 5: СФЕРА-КАПСУЛА
  if (Self.FColliderType = ctSphere) and (Other.FColliderType = ctCapsule) then
  begin
    if R3D_CheckCollisionCapsuleSphere(Other.FCapsule, Self.FPosition, Self.FSphereRadius) then
    begin
      penetration := R3D_CheckPenetrationCapsuleSphere(
        Other.FCapsule,
        Self.FPosition,
        Self.FSphereRadius
      );

      if penetration.collides then
      begin
        if not Self.FIsStatic then
        begin
          correction := Vector3Scale(penetration.normal, penetration.depth * PenetrationCorrectionFactor);
          Self.FPosition := Vector3Add(Self.FPosition, correction);
          Self.UpdateCollider;
        end;

        if not Other.FIsStatic then
        begin
          correction := Vector3Scale(penetration.normal, -penetration.depth * PenetrationCorrectionFactor);
          Other.FPosition := Vector3Add(Other.FPosition, correction);
          Other.UpdateCollider;
        end;

        collisionNormal := penetration.normal;
        relativeVelocity := Vector3Subtract(Self.FVelocity, Other.FVelocity);
        impactForce := Vector3DotProduct(relativeVelocity, collisionNormal);

        if impactForce > MinImpactForce then
        begin
          if not Self.FIsStatic then
            Self.FVelocity := Vector3Add(Self.FVelocity,
              Vector3Scale(collisionNormal, impactForce * Elasticity));

          if not Other.FIsStatic then
            Other.FVelocity := Vector3Subtract(Other.FVelocity,
              Vector3Scale(collisionNormal, impactForce * Elasticity));
        end;

        Self.OnCollision(Other);
        Other.OnCollision(Self);
      end;
    end;
    Exit;
  end;

  // СЛУЧАЙ 6: КАПСУЛА-СФЕРА
  if (Self.FColliderType = ctCapsule) and (Other.FColliderType = ctSphere) then
  begin
    Other.Collision(Self);
    Exit;
  end;

  // СЛУЧАЙ 7: МЕШ-СФЕРА
  if (Self.FColliderType = ctMesh) and (Other.FColliderType = ctSphere) then
  begin
    if Self.FEnhancedCollider.isValid then
    begin
      movement := Vector3Scale(Other.FVelocity, deltaTime);
      originalMovement := movement;

      // Используем R3D функцию для сфера-меш (преобразуем сферу в капсулу)
      correctedMovement := EnhancedCollisionCheck(
        Other.FCapsule,
        movement,
        Self.FEnhancedCollider,
        Self.FModelTransform
      );

      if not Vector3Equals(correctedMovement, originalMovement, 0.001) then
      begin
        Other.FPosition := Vector3Add(Other.FPosition, correctedMovement);
        Other.FVelocity := Vector3Scale(correctedMovement, 1.0 / deltaTime);
        Other.UpdateCollider;

        Self.OnCollision(Other);
        Other.OnCollision(Self);
      end;
    end;
    Exit;
  end;

  // СЛУЧАЙ 8: СФЕРА-МЕШ
  if (Self.FColliderType = ctSphere) and (Other.FColliderType = ctMesh) then
  begin
    if Other.FEnhancedCollider.isValid then
    begin
      movement := Vector3Scale(Self.FVelocity, deltaTime);
      originalMovement := movement;

      correctedMovement := EnhancedCollisionCheck(
        Self.FCapsule,
        movement,
        Other.FEnhancedCollider,
        Other.FModelTransform
      );

      if not Vector3Equals(correctedMovement, originalMovement, 0.001) then
      begin
        Self.FPosition := Vector3Add(Self.FPosition, correctedMovement);
        Self.FVelocity := Vector3Scale(correctedMovement, 1.0 / deltaTime);
        Self.UpdateCollider;

        Self.OnCollision(Other);
        Other.OnCollision(Self);
      end;
    end;
    Exit;
  end;
end;


// Проверка столкновений со всеми акторами
procedure TSpaceActor.Collision;
var i: Integer;
begin
  for i := 0 to Engine.Count-1 do
  begin
    if Engine.Items[i] <> Self then
      Collision(Engine.Items[i]);
  end;
end;

// Помечает актор как уничтоженный
procedure TSpaceActor.Dead;
begin
  if not FIsDead then
  begin
    FIsDead := True;
    FEngine.FDeadActorList.Add(Self);
  end;
end;

// Событие при столкновении (может быть переопределено в потомках)
procedure TSpaceActor.OnCollision(const Actor: TSpaceActor);
begin
  // Базовая реализация не делает ничего
end;

procedure TSpaceActor.Update(const DeltaTime: Single);
var
  forwardSpeedMultipilier, autoSteerInput, targetVisualBank: single;
  targetVelocity: TVector3;
  transform: TMatrix;
  clampedDeltaTime: Single;
  inputMagnitude: Single;
  currentSpeed, targetSpeedMagnitude: Single;
begin
  // Защита от слишком больших значений DeltaTime
  clampedDeltaTime := Min(DeltaTime, 0.033); // Максимум 33ms (30 FPS)

  // Защита от слишком маленьких значений
  if clampedDeltaTime <= 0.001 then
    Exit;

  // ========== 1. ПЛАВНОЕ СГЛАЖИВАНИЕ ВХОДНЫХ СИГНАЛОВ ==========
  FSmoothForward := SmoothDamp(FSmoothForward, InputForward, ThrottleResponse, clampedDeltaTime);
  FSmoothLeft := SmoothDamp(FSmoothLeft, InputLeft, ThrottleResponse, clampedDeltaTime);
  FSmoothUp := SmoothDamp(FSmoothUp, InputUp, ThrottleResponse, clampedDeltaTime);

  FSmoothPitchDown := SmoothDamp(FSmoothPitchDown, InputPitchDown, TurnResponse, clampedDeltaTime);
  FSmoothRollRight := SmoothDamp(FSmoothRollRight, InputRollRight, TurnResponse, clampedDeltaTime);
  FSmoothYawLeft := SmoothDamp(FSmoothYawLeft, InputYawLeft, TurnResponse, clampedDeltaTime);

  // ========== 2. НОРМАЛИЗАЦИЯ ВХОДНЫХ ЗНАЧЕНИЙ ==========
  // Нормализуем горизонтальное движение (вперед/назад + влево/вправо)
  inputMagnitude := Sqrt(FSmoothForward * FSmoothForward + FSmoothLeft * FSmoothLeft);
  if inputMagnitude > 1.0 then
  begin
    FSmoothForward := FSmoothForward / inputMagnitude;
    FSmoothLeft := FSmoothLeft / inputMagnitude;
  end;

  // Нормализуем вертикальное движение (вперед/назад + вверх/вниз)
  inputMagnitude := Sqrt(FSmoothForward * FSmoothForward + FSmoothUp * FSmoothUp);
  if inputMagnitude > 1.0 then
  begin
    FSmoothForward := FSmoothForward / inputMagnitude;
    FSmoothUp := FSmoothUp / inputMagnitude;
  end;

  // Нормализуем вращения
  inputMagnitude := Sqrt(FSmoothPitchDown * FSmoothPitchDown + FSmoothYawLeft * FSmoothYawLeft);
  if inputMagnitude > 1.0 then
  begin
    FSmoothPitchDown := FSmoothPitchDown / inputMagnitude;
    FSmoothYawLeft := FSmoothYawLeft / inputMagnitude;
  end;

  // ========== 3. ОГРАНИЧЕНИЕ ЗНАЧЕНИЙ ==========
  FSmoothForward := Clamp(FSmoothForward, -1.0, 1.0);
  FSmoothLeft := Clamp(FSmoothLeft, -1.0, 1.0);
  FSmoothUp := Clamp(FSmoothUp, -1.0, 1.0);
  FSmoothPitchDown := Clamp(FSmoothPitchDown, -1.0, 1.0);
  FSmoothRollRight := Clamp(FSmoothRollRight, -1.0, 1.0);
  FSmoothYawLeft := Clamp(FSmoothYawLeft, -1.0, 1.0);

  // ========== 4. РАСЧЕТ СКОРОСТИ ДВИЖЕНИЯ ==========
  // Flying in reverse should be slower
  if FSmoothForward > 0.0 then
    forwardSpeedMultipilier := 1.0
  else
    forwardSpeedMultipilier := 0.33;

  // Расчет целевой скорости
  targetVelocity := Vector3Zero();

  // Основное движение (вперед/назад)
  targetVelocity := Vector3Add(targetVelocity,
    Vector3Scale(GetForward(), MaxSpeed * forwardSpeedMultipilier * FSmoothForward));

  // Боковое движение (страфинг) - медленнее основного
  targetVelocity := Vector3Add(targetVelocity,
    Vector3Scale(GetLeft(), MaxSpeed * 0.5 * FSmoothLeft));

  // Вертикальное движение - медленнее основного
  targetVelocity := Vector3Add(targetVelocity,
    Vector3Scale(GetUp(), MaxSpeed * 0.5 * FSmoothUp));

  // ========== 5. ПЛАВНОЕ ИЗМЕНЕНИЕ СКОРОСТИ ==========
  // Сглаживаем каждую компоненту скорости отдельно
  FVelocity.x := SmoothDamp(FVelocity.x, targetVelocity.x, 1.5, clampedDeltaTime);
  FVelocity.y := SmoothDamp(FVelocity.y, targetVelocity.y, 1.5, clampedDeltaTime);
  FVelocity.z := SmoothDamp(FVelocity.z, targetVelocity.z, 1.5, clampedDeltaTime);

  // Ограничиваем максимальную скорость
  currentSpeed := Vector3Length(FVelocity);
  if currentSpeed > MaxSpeed then
    FVelocity := Vector3Scale(Vector3Normalize(FVelocity), MaxSpeed);

  // Дополнительное затухание скорости при отсутствии ввода
  if (Abs(FSmoothForward) < 0.05) and (Abs(FSmoothLeft) < 0.05) and (Abs(FSmoothUp) < 0.05) then
  begin
    // Постепенное замедление
    FVelocity := Vector3Scale(FVelocity, 0.995);
  end;

  // ========== 6. ОБНОВЛЕНИЕ ПОЗИЦИИ ==========
  FPosition := Vector3Add(FPosition, Vector3Scale(FVelocity, clampedDeltaTime));

  // ========== 7. ПРИМЕНЕНИЕ ВРАЩЕНИЙ ==========
  // Применяем вращения с учетом плавности
  if Abs(FSmoothRollRight) > 0.01 then
    RotateLocalEuler(Vector3Create(0, 0, 1), FSmoothRollRight * TurnRate * clampedDeltaTime);

  if Abs(FSmoothPitchDown) > 0.01 then
    RotateLocalEuler(Vector3Create(1, 0, 0), FSmoothPitchDown * TurnRate * clampedDeltaTime);

  if Abs(FSmoothYawLeft) > 0.01 then
    RotateLocalEuler(Vector3Create(0, 1, 0), FSmoothYawLeft * TurnRate * clampedDeltaTime);

  // ========== 8. АВТОВЫРАВНИВАНИЕ К ГОРИЗОНТУ ==========
  if (FAlignToHorizon) and (Abs(GetForward().y) < 0.8) then
  begin
    autoSteerInput := GetRight().y;
    if Abs(autoSteerInput) > 0.01 then
      RotateLocalEuler(Vector3Create(0, 0, 1), autoSteerInput * TurnRate * 0.5 * clampedDeltaTime);
  end;

  // ========== 9. ВИЗУАЛЬНЫЙ ЭФФЕКТ КРЕНА ==========
  targetVisualBank := (-30 * DEG2RAD * FSmoothYawLeft) + (-15 * DEG2RAD * FSmoothLeft);
  FVisualBank := SmoothDamp(FVisualBank, targetVisualBank, 10, clampedDeltaTime);
  FVisualRotation := QuaternionMultiply(FRotation, QuaternionFromAxisAngle(Vector3Create(0, 0, 1), FVisualBank));

  // ========== 10. ОБНОВЛЕНИЕ ТРАНСФОРМАЦИИ МОДЕЛИ ==========
  transform := MatrixTranslate(FPosition.x, FPosition.y, FPosition.z);
  transform := MatrixMultiply(QuaternionToMatrix(FVisualRotation), transform);
  transform := MatrixMultiply(MatrixScale(FScale, FScale, FScale), transform);
  FModelTransform := transform;

  // ========== 11. ОБНОВЛЕНИЕ ЛУЧА ДЛЯ КОЛЛИЗИЙ ==========
  FRay.direction := GetForward;
  FRay.position := Position;

  // ========== 12. ОБНОВЛЕНИЕ КОЛЛАЙДЕРА ==========
  UpdateCollider;

  FAABB := GetWorldAABB;

  // ========== 13. ОТЛАДОЧНАЯ ИНФОРМАЦИЯ (Код говно так что наврядли поможет) ==========
  {$IFDEF DEBUG}
  if (GetFrameTime() > 0) and (GetFrameTime() < 1) then
  begin
    // Можно добавить отладочный вывод при необходимости
    if Vector3Length(FVelocity) > MaxSpeed * 1.05 then
      TraceLog(LOG_WARNING, PChar(Format('Speed exceeded! Speed: %.2f, Max: %.2f',
        [Vector3Length(FVelocity), MaxSpeed])));
  end;
  {$ENDIF}
end;
{
procedure TSpaceActor.Update(const DeltaTime: Single);
var
  forwardSpeedMultipilier, autoSteerInput, targetVisualBank: single;
  targetVelocity: TVector3;
  transform: TMatrix;
  clampedDeltaTime: Single;
begin
  // Защита от слишком больших значений DeltaTime
  clampedDeltaTime := Min(DeltaTime, 0.033); // Максимум 33ms (30 FPS)

  // Плавное сглаживание входных сигналов
  FSmoothForward := SmoothDamp(FSmoothForward, InputForward, ThrottleResponse, clampedDeltaTime);
  FSmoothLeft := SmoothDamp(FSmoothLeft, InputLeft, ThrottleResponse, clampedDeltaTime);
  FSmoothUp := SmoothDamp(FSmoothUp, InputUp, ThrottleResponse, clampedDeltaTime);

  // Ограничиваем значения, чтобы избежать резких скачков
  FSmoothForward := Clamp(FSmoothForward, -1.0, 1.0);
  FSmoothLeft := Clamp(FSmoothLeft, -1.0, 1.0);
  FSmoothUp := Clamp(FSmoothUp, -1.0, 1.0);

  // Flying in reverse should be slower
  forwardSpeedMultipilier := IfThen(FSmoothForward > 0.0, 1.0, 0.33);

  // Расчет целевой скорости
  targetVelocity := Vector3Zero();
  targetVelocity := Vector3Add(
    targetVelocity,
    Vector3Scale(GetForward(), MaxSpeed * forwardSpeedMultipilier * FSmoothForward)
  );

  targetVelocity := Vector3Add(
    targetVelocity,
    Vector3Scale(GetUp(), MaxSpeed * 0.5 * FSmoothUp)
  );

  targetVelocity := Vector3Add(
    targetVelocity,
    Vector3Scale(GetLeft(), MaxSpeed * 0.5 * FSmoothLeft)
  );

  // Плавное изменение скорости
  FVelocity := SmoothDamp(FVelocity, targetVelocity, 2.5, clampedDeltaTime);

  // Обновление позиции
  FPosition := Vector3Add(FPosition, Vector3Scale(FVelocity, clampedDeltaTime));

  // Вращения
  FSmoothPitchDown := SmoothDamp(FSmoothPitchDown, InputPitchDown, TurnResponse, clampedDeltaTime);
  FSmoothRollRight := SmoothDamp(FSmoothRollRight, InputRollRight, TurnResponse, clampedDeltaTime);
  FSmoothYawLeft := SmoothDamp(FSmoothYawLeft, InputYawLeft, TurnResponse, clampedDeltaTime);

  // Ограничиваем вращения
  FSmoothPitchDown := Clamp(FSmoothPitchDown, -1.0, 1.0);
  FSmoothRollRight := Clamp(FSmoothRollRight, -1.0, 1.0);
  FSmoothYawLeft := Clamp(FSmoothYawLeft, -1.0, 1.0);

  // Применяем вращения
  RotateLocalEuler(Vector3Create(0, 0, 1), FSmoothRollRight * TurnRate * clampedDeltaTime);
  RotateLocalEuler(Vector3Create(1, 0, 0), FSmoothPitchDown * TurnRate * clampedDeltaTime);
  RotateLocalEuler(Vector3Create(0, 1, 0), FSmoothYawLeft * TurnRate * clampedDeltaTime);

  // Auto-roll to align to horizon
  if (FAlignToHorizon) and (abs(GetForward().y) < 0.8) then
  begin
    autoSteerInput := GetRight().y;
    RotateLocalEuler(Vector3Create(0, 0, 1), autoSteerInput * TurnRate * 0.5 * clampedDeltaTime);
  end;

  // Visual bank effect
  targetVisualBank := (-30 * DEG2RAD * FSmoothYawLeft) + (-15 * DEG2RAD * FSmoothLeft);
  FVisualBank := SmoothDamp(FVisualBank, targetVisualBank, 10, clampedDeltaTime);
  FVisualRotation := QuaternionMultiply(FRotation, QuaternionFromAxisAngle(Vector3Create(0, 0, 1), FVisualBank));

  // Sync model transform
  transform := MatrixTranslate(FPosition.x, FPosition.y, FPosition.z);
  transform := MatrixMultiply(QuaternionToMatrix(FVisualRotation), transform);
  transform := MatrixMultiply(MatrixScale(Scale, Scale, Scale), transform);
  FModelTransform := transform;

  // Update ray
  FRay.direction := GetForward;
  FRay.position := Position;

  // Update collider
  UpdateCollider;
end;
}
{
procedure TSpaceActor.Update(const DeltaTime: Single);
var
  forwardSpeedMultipilier, autoSteerInput, targetVisualBank: single;
  targetVelocity: TVector3;
  transform: TMatrix;
  targetSpeed: Single;
  acceleration: Single;
  i: Integer;
  other: TSpaceActor;
  movement, correctedMovement: TVector3;
begin
  // Сначала обновляем текущую скорость на основе ввода
  targetSpeed := FMaxSpeed * Abs(InputForward); // Целевая скорость зависит от ввода


  acceleration := FThrottleResponse * DeltaTime; // Скорость изменения скорости

  if InputForward > 0 then
  begin
    // Разгон вперед
    FCurrentSpeed := Min(FCurrentSpeed + acceleration * targetSpeed, targetSpeed);
  end
  else if InputForward < 0 then
  begin
    // Торможение или движение назад
    FCurrentSpeed := Max(FCurrentSpeed - acceleration * targetSpeed, -targetSpeed * 0.33);
  end
  else
  begin
    // Плавное замедление при отсутствии ввода
    FCurrentSpeed := SmoothDamp(FCurrentSpeed, 0, 5.0, DeltaTime);
  end;

  //Теперь рассчитываем движение с учетом текущей скорости
  forwardSpeedMultipilier := ifthen(FCurrentSpeed > 0.0, 1.0, 0.33);

  // Плавность управления (оставляем без изменений)
  FSmoothForward := SmoothDamp(FSmoothForward, InputForward, ThrottleResponse, DeltaTime);
  FSmoothLeft := SmoothDamp(FSmoothLeft, InputLeft, ThrottleResponse, DeltaTime);
  FSmoothUp := SmoothDamp(FSmoothUp, InputUp, ThrottleResponse, DeltaTime);

  // Рассчитываем целевую скорость
  targetVelocity := Vector3Zero();
  targetVelocity := Vector3Add(
    targetVelocity,
    Vector3Scale(GetForward(), FCurrentSpeed * forwardSpeedMultipilier)
  );

  targetVelocity := Vector3Add(
    targetVelocity,
    Vector3Scale(GetUp(), FMaxSpeed * {0.5} 0.2 * FSmoothUp)
  );

  targetVelocity := Vector3Add(
    targetVelocity,
    Vector3Scale(GetLeft(), FMaxSpeed *{ 0.5} 0.2 * FSmoothLeft)
  );

  // Обновляем скорость с учетом инерции
  FVelocity := SmoothDamp(FVelocity, targetVelocity, 2.5, DeltaTime);

  // Сохраняем предполагаемое движение
  movement := Vector3Scale(FVelocity, DeltaTime);

  // Обновляем позицию (предварительно)
  FPosition := Vector3Add(FPosition, movement);

  // Обработка вращения
  FSmoothPitchDown := SmoothDamp(FSmoothPitchDown, InputPitchDown, TurnResponse, DeltaTime);
  FSmoothRollRight := SmoothDamp(FSmoothRollRight, InputRollRight, TurnResponse, DeltaTime);
  FSmoothYawLeft := SmoothDamp(FSmoothYawLeft, InputYawLeft, TurnResponse, DeltaTime);

  // Применение вращения
  RotateLocalEuler(Vector3Create(0, 0, 1), FSmoothRollRight * TurnRate * DeltaTime);
  RotateLocalEuler(Vector3Create(1, 0, 0), FSmoothPitchDown * TurnRate * DeltaTime);
  RotateLocalEuler(Vector3Create(0, 1, 0), FSmoothYawLeft * TurnRate * DeltaTime);

  // Автоматическое выравнивание к горизонту
  if (FAlignToHorizon) and (abs(GetForward().y) < 0.8) then
  begin
    autoSteerInput := GetRight().y;
    RotateLocalEuler(Vector3Create(0, 0, 1), autoSteerInput * TurnRate * 0.5 * DeltaTime);
  end;

  // Визуальный крен при поворотах
  targetVisualBank := (-30 * DEG2RAD * FSmoothYawLeft) + (-15 * DEG2RAD * FSmoothLeft);
  FVisualBank := SmoothDamp(FVisualBank, targetVisualBank, 10, DeltaTime);
  FVisualRotation := QuaternionMultiply(FRotation, QuaternionFromAxisAngle(Vector3Create(0, 0, 1), FVisualBank));

  // Обновление коллайдера
  UpdateCollider;

  // Обновление матрицы трансформации модели
  transform := MatrixTranslate(FPosition.x, FPosition.y, FPosition.z);
  transform := MatrixMultiply(QuaternionToMatrix(FVisualRotation), transform);
  transform := MatrixMultiply(MatrixScale(Scale, Scale, Scale), transform);
  FModelTransform := transform;

  // Обновление луча (для проверки пересечений)
  FRay.direction := GetForward;
  FRay.position := Position;
end;
}
// Отрисовка актора
procedure TSpaceActor.Render;
var
  Model: PR3D_Model;
begin
  if not FVisible then Exit;

  if Assigned(GlobalModelManager) then
    Model := GlobalModelManager.GetModel(FModelRef)
  else
    Model := nil;

  if (Model <> nil) and (Model^.meshCount > 0) then
    R3D_DrawModelPro(Model^, FModelTransform);



end;

// Функция для получения общего радиуса (для broad phase)
function TSpaceActor.GetBroadRadius: Single;
begin
  case FColliderType of
    ctSphere: Result := FSphereRadius * FScale;
    ctCapsule: Result := FCapsuleRadius * FScale + FCapsuleHeight * FScale * 0.5;
    ctMesh:
      if FEnhancedCollider.isValid then
        Result := FEnhancedCollider.radius * FScale
      else
        Result := 1.0;
    else Result := 1.0;
  end;
end;

// Получение вектора "вперед"
function TSpaceActor.GetForward: TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(0,0,1), FRotation);
end;

// Получение вектора "вперед" с заданной дистанцией
function TSpaceActor.GetForward(Distance: Single): TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(0,0,Distance), FRotation);
end;

// Получение вектора "назад"
function TSpaceActor.GetBack: TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(0,0,-1), FRotation);
end;

// Получение вектора "назад" с заданной дистанцией
function TSpaceActor.GetBack(Distance: Single): TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(0,0,-Distance), FRotation);
end;

// Получение вектора "вправо"
function TSpaceActor.GetRight: TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(-1,0,0), FRotation);
end;

// Получение вектора "вправо" с заданной дистанцией
function TSpaceActor.GetRight(Distance: Single): TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(-Distance,0,0), FRotation);
end;

// Получение вектора "влево"
function TSpaceActor.GetLeft: TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(1,0,0), FRotation);
end;

// Получение вектора "влево" с заданной дистанцией
function TSpaceActor.GetLeft(Distance: Single): TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(Distance,0,0), FRotation);
end;

// Получение вектора "вверх"
function TSpaceActor.GetUp: TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(0,1,0), FRotation);
end;

// Получение вектора "вверх" с заданной дистанцией
function TSpaceActor.GetUp(Distance: Single): TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(0,Distance,0), FRotation);
end;

// Получение вектора "вниз"
function TSpaceActor.GetDown: TVector3;
begin
  result := Vector3RotateByQuaternion(Vector3Create(0,-1,0), FRotation);
end;

// Получение вектора "вниз" с заданной дистанцией
function TSpaceActor.GetDown(Distance: Single): TVector3;
begin
  result:= Vector3RotateByQuaternion(Vector3Create(0,-Distance,0), FRotation);
end;

// Получение вектора скорости
function TSpaceActor.GetVelocity: TVector3;
begin
    Result := FVelocity;
end;

// Получение текущей скорости (длина вектора скорости)
function TSpaceActor.GetSpeed: Single;
begin
    Result := Vector3Length(FVelocity);
end;

// Преобразование точки из локальных координат в мировые
function TSpaceActor.TransformPoint(point: TVector3): TVector3;
var mPos, mRot, matrix: TMatrix;
begin
  mPos:= MatrixTranslate(FPosition.x, FPosition.y, FPosition.z);
  mRot:= QuaternionToMatrix(FRotation);
  matrix:= MatrixMultiply(mRot, mPos);
  result:= Vector3Transform(point, matrix);
end;

// Вращение вокруг локальной оси на заданный угол
procedure TSpaceActor.RotateLocalEuler(axis: TVector3; degrees: single);
var radians: single;
begin
  radians:= degrees * DEG2RAD;
  FRotation:= QuaternionMultiply(FRotation, QuaternionFromAxisAngle(axis, radians));
end;

// Поворот к другому актору
procedure TSpaceActor.RotationToActor(targetActor: TSpaceActor;
  z_axis: boolean; deflection: Single);
var
  matrix: TMatrix;
  rotation_: TQuaternion;
  dis, direction: TVector3;
begin
  dis := Vector3Subtract(FPosition, targetActor.Position);
  direction := Vector3Normalize(dis);
  if z_axis then // Получение матрицы взгляда с учетом Z-оси
  matrix := MatrixLookAt(Vector3Zero, direction, Vector3Create(0,1,1))
  else
  matrix := MatrixLookAt(Vector3Zero, direction, Vector3Create(0,1,0));
  rotation_ := QuaternionInvert(QuaternionFromMatrix(matrix));
  FRotation := QuaternionSlerp(FRotation, rotation_, GetFrameTime * deflection * RAD2DEG);
end;

// Поворот к заданному вектору
{procedure TSpaceActor.RotationToVector(target: TVector3; z_axis: boolean; deflection: Single);
var
  matrix: TMatrix;
  rotation_: TQuaternion;
  dis, direction: TVector3;
begin
  dis := Vector3Subtract(FPosition, target);
  direction := Vector3Normalize(dis);
  if z_axis then // Получение матрицы взгляда с учетом Z-оси
  matrix := MatrixLookAt(Vector3Zero, direction, Vector3Create(0,1,1))
  else
  matrix := MatrixLookAt(Vector3Zero, direction, Vector3Create(0,1,0));
  rotation_ := QuaternionInvert(QuaternionFromMatrix(matrix));
  FRotation := QuaternionSlerp(FRotation, rotation_, GetFrameTime * deflection * RAD2DEG);
end;}

// === ИСПРАВЛЕННАЯ Версия: стабильный поворот к вектору ===
procedure TSpaceActor.RotationToVector(target: TVector3; z_axis: boolean; deflection: Single);
var
  toTarget, forwardVec, rotationAxis: TVector3;
  angle, maxAngle: Single;
  targetRotation: TQuaternion;
begin
  toTarget := Vector3Normalize(Vector3Subtract(target, FPosition));
  forwardVec := GetForward();

  // Если цель уже впереди — не вращаем
  if Vector3DistanceSqr(toTarget, forwardVec) < 0.0001 then Exit;

  // Вычисляем угол и ось вращения
  angle := ArcCos(Clamp(Vector3DotProduct(forwardVec, toTarget), -1.0, 1.0));
  if angle < 0.001 then Exit;

  rotationAxis := Vector3Normalize(Vector3CrossProduct(forwardVec, toTarget));

  // Ограничиваем угол поворота за кадр (deflection — это градусы в секунду)
  maxAngle := deflection * GetFrameTime * DEG2RAD;
  if angle > maxAngle then angle := maxAngle;

  // Создаём кватернион поворота
  targetRotation := QuaternionFromAxisAngle(rotationAxis, angle);
  FRotation := QuaternionNormalize(QuaternionMultiply(targetRotation, FRotation));
end;

// Вспомогательная функция для разницы углов

function AngleDiff(a, b: Single): Single;
var
  diff: Single;
begin
  diff := a - b;
  while diff > PI do diff := diff - 2 * PI;
  while diff < -PI do diff := diff + 2 * PI;
  Result := diff;
end;

procedure TSpaceActor.RotateTowards(target: TVector3; maxDegreesPerSecond: Single; deltaTime: Single);
var
  toTarget, forwardVec: TVector3;
  angleToTarget: Single;
  rotationAxis: TVector3;
  maxRadians: Single;
begin
  toTarget := Vector3Subtract(target, FPosition);
  if Vector3Length(toTarget) < 0.0001 then Exit;
  toTarget := Vector3Normalize(toTarget);

  forwardVec := GetForward();

  // Вычисляем угол между текущим направлением и целью
  angleToTarget := ArcCos(Clamp(Vector3DotProduct(forwardVec, toTarget), -1.0, 1.0));

  // Если цель уже впереди - не вращаемся
  if angleToTarget < 0.01 then Exit;

  // Ось вращения = векторное произведение (перпендикуляр к обоим векторам)
  rotationAxis := Vector3CrossProduct(forwardVec, toTarget);
  rotationAxis := Vector3Normalize(rotationAxis);

  // Максимальный угол поворота за кадр
  maxRadians := maxDegreesPerSecond * deltaTime * DEG2RAD;

  // Поворачиваем не больше чем максимальный угол
  if angleToTarget > maxRadians then
    angleToTarget := maxRadians;

  // Применяем поворот
  FRotation := QuaternionMultiply(
    QuaternionFromAxisAngle(rotationAxis, angleToTarget),
    FRotation
  );
  FRotation := QuaternionNormalize(FRotation);
end;



procedure TSpaceActor.SetModelByName(const ModelPath: string; Flags: R3D_ImportFlags = 0);
begin
  FModelPath := ModelPath;  //

  if Assigned(GlobalModelManager) then
  begin
    if FModelRef.Handle >= 0 then
      GlobalModelManager.ReleaseModel(FModelRef);

    FModelRef := GlobalModelManager.AcquireModel(ModelPath, Flags);

    if FModelRef.Handle < 0 then
      TraceLog(LOG_ERROR, PChar('Failed to load model: ' + ModelPath))
    else
      UpdateCollider;
  end;
end;

procedure TSpaceActor.SetModelWithEnhancedByName(const ModelPath: string;
  const EnhancedModelPath: string; Flags: R3D_ImportFlags);
begin
  FModelPath := ModelPath;  //

  if Assigned(GlobalModelManager) then
  begin
    if FModelRef.Handle >= 0 then
      GlobalModelManager.ReleaseModel(FModelRef);

    FModelRef := GlobalModelManager.AcquireModelWithEnhanced(ModelPath, EnhancedModelPath, Flags);

   if Assigned(GlobalModelManager) then
    FEnhancedModel := GlobalModelManager.GetEnhancedModel(FModelRef)^
  else
    FEnhancedModel := Default(TModel);

    //EnhancedModel :=
   // FModel := Model;

    if FModelRef.Handle < 0 then
      TraceLog(LOG_ERROR, PChar('Failed to load model: ' + ModelPath))
    else
      UpdateCollider;
  end;
end;

procedure TSpaceActor.SetModelCopyByName(const ModelPath: string;
  Flags: R3D_ImportFlags = 0);
var
  Model: PR3D_Model;
begin
  FModelPath := ModelPath;

  if Assigned(GlobalModelManager) then
  begin
    // Освобождаем предыдущую модель
    if FModelRef.Handle >= 0 then
      GlobalModelManager.ReleaseModel(FModelRef);

    // Загружаем новую независимую копию
    FModelRef := GlobalModelManager.LoadModelCopy(ModelPath, Flags);

    if FModelRef.Handle < 0 then
      TraceLog(LOG_ERROR, PChar('Failed to load model copy: ' + ModelPath))
    else
      UpdateCollider;
  end;

  // Получаем указатель на загруженную модель
  if Assigned(GlobalModelManager) and (FModelRef.Handle >= 0) then
  begin
    Model := GlobalModelManager.GetModel(FModelRef);
    //if Model <> nil then
    //  FModel := Model^;
  end;
end;

procedure TSpaceActor.SetModelCopyFromMemory(const Data: Pointer;
  Size: Cardinal; const Hint: string; Flags: R3D_ImportFlags = 0);
var
  Model: PR3D_Model;
begin
  FModelPath := 'memory:' + Hint;

  if Assigned(GlobalModelManager) then
  begin
    // Освобождаем предыдущую модель
    if FModelRef.Handle >= 0 then
      GlobalModelManager.ReleaseModel(FModelRef);

    // Загружаем новую независимую копию из памяти
    FModelRef := GlobalModelManager.LoadModelCopyFromMemory(Data, Size, Hint, Flags);

    if FModelRef.Handle < 0 then
      TraceLog(LOG_ERROR, PChar('Failed to load model copy from memory: ' + Hint))
    else
      UpdateCollider;
  end;

  // Получаем указатель на загруженную модель
  if Assigned(GlobalModelManager) and (FModelRef.Handle >= 0) then
  begin
    Model := GlobalModelManager.GetModel(FModelRef);
    if Model <> nil then
      FModel := Model^;
  end;
end;





end.
