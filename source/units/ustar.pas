unit uStar;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, SpaceEngine, raylib, raymath, r3d;

type
  { TStar }
  TStar = class(TSpaceActor)
  private
    FLight: TR3D_Light; // Только один слабый источник
    FStarColor: TColorB;
    FEnergyPulse: Single;
    FStarMesh: TR3D_Mesh;
    FMaterial: TR3D_Material;
  public
    constructor Create(const AParent: TSpaceEngine); override;
    destructor Destroy; override;
    procedure Render; override;
    procedure Update(const DeltaTime: Single); override;
 end;



implementation

function GetRandomStarColor: TColorB;
var
  StarType: Integer;
begin
  StarType := Random(100);

  if StarType < 5 then        // 5% - Синие гиганты (класс O/B)
    Result := ColorCreate(170, 190, 255, 255)
  else if StarType < 15 then  // 10% - Белые (класс A)
    Result := ColorCreate(240, 240, 255, 255)
  else if StarType < 35 then  // 20% - Желто-белые (класс F)
    Result := ColorCreate(255, 245, 235, 255)
  else if StarType < 75 then  // 40% - Желтые (класс G, как Солнце)
    Result := ColorCreate(255, 220, 180, 255)
  else if StarType < 95 then  // 20% - Оранжевые (класс K)
    Result := ColorCreate(255, 190, 140, 255)
  else                        // 5% - Красные (класс M)
    Result := ColorCreate(255, 100, 50, 255);
end;

{ TStar }
procedure SafeFreeMem(var Ptr: Pointer);
begin
  if Assigned(Ptr) then
  begin
    FreeMem(Ptr);
    Ptr := nil;
  end;
end;

function R3D_LoadModelFromMesh(mesh: TR3D_Mesh): TR3D_Model;
var
  model: TR3D_Model;
begin
  // Полная инициализация нулями
  Result := Default(TR3D_Model);

  try
    // Выделяем память для массива мешей (1 элемент)
    Result.meshes := AllocMem(SizeOf(TR3D_Mesh));
    Result.meshes^ := mesh;
    Result.meshCount := 1;

    // MeshData - не используется (nil)
    Result.meshData := nil;

    // Выделяем память для массива материалов (1 элемент)
    Result.materials := AllocMem(SizeOf(TR3D_Material));
    Result.materials^ := R3D_GetDefaultMaterial();
    Result.materialCount := 1;

    // Выделяем память для массива индексов материалов (1 элемент)
    Result.meshMaterials := AllocMem(SizeOf(Integer));
    Result.meshMaterials^ := 0;  // Индекс первого материала

    // Копируем ограничивающий прямоугольник
    Result.aabb := mesh.aabb;

    // Скелет не инициализируется (пустая структура)
    // Уже инициализировано Default(TR3D_Skeleton)

  except
    // Освобождаем память в случае ошибки
    SafeFreeMem(Result.meshes);
    SafeFreeMem(Result.materials);
    SafeFreeMem(Result.meshMaterials);
    raise;
  end;
end;
constructor TStar.Create(const AParent: TSpaceEngine);

begin
  inherited Create(AParent);

  FStarColor := GetRandomStarColor;
  FStarMesh := R3D_GenMeshSphere(40.0, 32, 32); // Уменьшили детализацию  ;

  // Настройка материала звезды
 FMaterial.transparencyMode := R3D_TRANSPARENCY_ALPHA;
 FMaterial.albedo.color := FStarColor;
 FMaterial.emission.color := FStarColor;
 FMaterial.emission.energy := 0.0; // Ярче для компенсации
 FMaterial.orm.occlusion := 0.0;
 FMaterial.orm.roughness := 0.0; // Более гладкая

 ActorModel :=  R3D_LoadModel('data' + '/models/objects/sun.glb');


 // **ТОЛЬКО ОДИН Directional Light БЕЗ ТЕНЕЙ**
 FLight := R3D_CreateLight(R3D_LIGHT_DIR);
 R3D_SetLightDirection(FLight, Vector3Normalize(Vector3Create(0, 0.2, -1)));
 R3D_SetLightActive(FLight, True);
 R3D_SetLightRange(FLight, 16.0);
 R3D_SetShadowSoftness(FLight, 2.0);
 R3D_SetShadowDepthBias(FLight, 0.01);
 R3D_SetLightEnergy(FLight, 1.0); // Умеренная яркость
 R3D_SetLightColor(FLight, FStarColor);
 R3D_EnableShadow(FLight);

 Position := Vector3Create(0, -200, 200);
 Scale := 1.0;
 DoCollision := TRUE;
 AlignToHorizon := False;
 MaxSpeed := 0;
 IsStatic := True;
 FEnergyPulse := 0;
// ColliderType:= ctSphere;
// self.SphereColliderSize:= 50.0;
 //SetColliderFromMesh(FStarMesh);
end;

destructor TStar.Destroy;

begin


  if R3D_IsLightExist(FLight) then
  R3D_DestroyLight(FLight);

  if R3D_IsMeshValid(FStarMesh) then
  R3D_UnloadMesh(FStarMesh);

  R3D_UnloadMaterial(FMaterial);

  inherited Destroy;
end;

procedure TStar.Render;
begin
  inherited Render;
 // R3D_DrawMesh(FStarMesh, FMaterial, position, scale);
end;

procedure TStar.Update(const DeltaTime: Single);
const
  MinEnergy = 0.9;
  MaxEnergy = 1.1; // Меньшая пульсация для стабильности
  PulseSpeed = 0.1;
var
  PulseFactor: Single;
begin
  inherited Update(DeltaTime);
  // Слабая пульсация (чтобы не отвлекать)
  FEnergyPulse := FEnergyPulse + DeltaTime * PulseSpeed;
  PulseFactor := (Sin(FEnergyPulse) + 1) * 0.5;

  // Обновляем свечение
 FMaterial.emission.energy :=
   Lerp(MinEnergy * 4.0, MaxEnergy * 4.0, PulseFactor);

  // Обновляем свет
  if R3D_IsLightExist(FLight) then
  begin
    R3D_SetLightEnergy(FLight,
      Lerp(MinEnergy, MaxEnergy, PulseFactor)
    );
  end;


end;

end.

