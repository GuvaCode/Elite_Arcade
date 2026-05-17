unit Enhanced;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, r3d, raylib, raymath;

type
  TEnhancedCollider = record
    meshData: TR3D_MeshData;
    boundingBox: TBoundingBox;
    center: TVector3;
    radius: Single;
    isValid: Boolean;
  end;


  // СИСТЕМА КОЛЛИЗИЙ ДЛЯ СЛОЖНЫХ МОДЕЛЕЙ
  function CreateEnhancedColliderFromModel(model: TModel): TEnhancedCollider;

  function GetScaleEnhancedCollider(scale: Single; collider: TEnhancedCollider): TEnhancedCollider;

  function EnhancedCollisionCheck(capsule: TR3D_Capsule; var movement: TVector3;
  collider: TEnhancedCollider; transform: TMatrix): TVector3;

  function EnhancedGroundedCheck(capsule: TR3D_Capsule; collider: TEnhancedCollider;
  transform: TMatrix): Boolean;

  function GetBoxCenter(box: TBoundingBox): TVector3;
  function GetCapsuleCenter(capsule: TR3D_Capsule): TVector3;



  function CreateMatrixFromPositionAndDirection(const Pos, Dir: TVector3): TMatrix;


implementation
uses Math;



function CreateEnhancedColliderFromModel(model: TModel): TEnhancedCollider;
var
  i, j, k: Integer;
  totalVertices, totalIndices: Integer;
  vertices: PVector3;
  normals: PVector3;
  indices: PWord;
  triangleCount: Integer;
  meshData: TR3D_MeshData;
  r3dVertex: PR3D_Vertex;
  v1, v2, v3: TVector3;
  n1, n2, n3: TVector3;
  idx: LongWord;
begin
  // Инициализация результата
  Result.meshData := Default(TR3D_MeshData);
  Result.boundingBox.min := Vector3Create(9999, 9999, 9999);
  Result.boundingBox.max := Vector3Create(-9999, -9999, -9999);
  Result.isValid := False;

  // Проверка наличия мешей
  if model.meshCount = 0 then
  begin
    WriteLn('ERROR: Model has no meshes');
    Exit;
  end;

  WriteLn('INFO: ENHANCED: Model has ', model.meshCount, ' meshes');

  // ПРЕДВАРИТЕЛЬНЫЙ ПРОСЧЕТ
  totalVertices := 0;
  totalIndices := 0;

  for i := 0 to model.meshCount - 1 do
  begin
    triangleCount := model.meshes[i].triangleCount;
    totalIndices := totalIndices + triangleCount * 3;

    if (model.meshes[i].indices <> nil) and (triangleCount > 0) then
      totalVertices := totalVertices + triangleCount * 3
    else
      totalVertices := totalVertices + model.meshes[i].vertexCount;
  end;
  WriteLn('INFO: ENHANCED: Allocating ', totalVertices, ' vertices and ', totalIndices, ' indices');

  // Инициализируем meshData нулями
  meshData := Default(TR3D_MeshData);

  // Устанавливаем capacity
  meshData.vertexCapacity := totalVertices;
  meshData.indexCapacity := totalIndices;
  meshData.vertexCount := 0;
  meshData.indexCount := 0;

  // Выделяем память для вершин и индексов
  if totalVertices > 0 then
    GetMem(meshData.vertices, totalVertices * SizeOf(TR3D_Vertex));

  if totalIndices > 0 then
    GetMem(meshData.indices, totalIndices * SizeOf(UInt32));

  // Проверяем, что память выделилась
  if (totalVertices > 0) and (meshData.vertices = nil) then
  begin
    WriteLn('ERROR: ENHANCED: Failed to allocate vertex memory');
    if meshData.indices <> nil then
      FreeMem(meshData.indices);
    Exit;
  end;

  if (totalIndices > 0) and (meshData.indices = nil) then
  begin
    WriteLn('ERROR: ENHANCED: Failed to allocate index memory');
    if meshData.vertices <> nil then
      FreeMem(meshData.vertices);
    Exit;
  end;

  // Инициализация указателей
  r3dVertex := meshData.vertices;
  idx := 0;

  // КОПИРОВАНИЕ ДАННЫХ
  for i := 0 to model.meshCount - 1 do
  begin
    vertices := PVector3(model.meshes[i].vertices);
    normals := PVector3(model.meshes[i].normals);
    indices := model.meshes[i].indices;
    triangleCount := model.meshes[i].triangleCount;

    if vertices = nil then Continue;

    // Вариант 1: если есть индексы
    if (indices <> nil) and (triangleCount > 0) then
    begin
      for j := 0 to triangleCount - 1 do
      begin
        k := j * 3;

        // Получаем вершины треугольника
        v1 := vertices[indices[k]];
        v2 := vertices[indices[k + 1]];
        v3 := vertices[indices[k + 2]];

        // Получаем нормали (если есть)
        if normals <> nil then
        begin
          n1 := normals[indices[k]];
          n2 := normals[indices[k + 1]];
          n3 := normals[indices[k + 2]];
        end
        else
        begin
          n1 := Vector3Create(0, 0, 0);
          n2 := Vector3Create(0, 0, 0);
          n3 := Vector3Create(0, 0, 0);
        end;

        // ВЕРШИНА 1
        r3dVertex^.position := v1;
        r3dVertex^.normal := n1;
        r3dVertex^.texcoord := Vector2Create(0, 0);
        r3dVertex^.color := WHITE;
        r3dVertex^.tangent := Vector4Create(0, 0, 0, 1);
        r3dVertex^.boneIds[0] := 0;
        r3dVertex^.boneIds[1] := 0;
        r3dVertex^.boneIds[2] := 0;
        r3dVertex^.boneIds[3] := 0;
        r3dVertex^.weights[0] := 0;
        r3dVertex^.weights[1] := 0;
        r3dVertex^.weights[2] := 0;
        r3dVertex^.weights[3] := 0;

        // Обновляем bounding box
        Result.boundingBox.min.x := Min(Result.boundingBox.min.x, v1.x);
        Result.boundingBox.min.y := Min(Result.boundingBox.min.y, v1.y);
        Result.boundingBox.min.z := Min(Result.boundingBox.min.z, v1.z);
        Result.boundingBox.max.x := Max(Result.boundingBox.max.x, v1.x);
        Result.boundingBox.max.y := Max(Result.boundingBox.max.y, v1.y);
        Result.boundingBox.max.z := Max(Result.boundingBox.max.z, v1.z);

        if meshData.indices <> nil then
          meshData.indices[idx] := meshData.vertexCount;
        Inc(idx);
        Inc(r3dVertex);
        Inc(meshData.vertexCount);

        // ВЕРШИНА 2
        r3dVertex^.position := v2;
        r3dVertex^.normal := n2;
        r3dVertex^.texcoord := Vector2Create(1, 0);
        r3dVertex^.color := WHITE;
        r3dVertex^.tangent := Vector4Create(0, 0, 0, 1);
        r3dVertex^.boneIds[0] := 0;
        r3dVertex^.boneIds[1] := 0;
        r3dVertex^.boneIds[2] := 0;
        r3dVertex^.boneIds[3] := 0;
        r3dVertex^.weights[0] := 0;
        r3dVertex^.weights[1] := 0;
        r3dVertex^.weights[2] := 0;
        r3dVertex^.weights[3] := 0;

        Result.boundingBox.min.x := Min(Result.boundingBox.min.x, v2.x);
        Result.boundingBox.min.y := Min(Result.boundingBox.min.y, v2.y);
        Result.boundingBox.min.z := Min(Result.boundingBox.min.z, v2.z);
        Result.boundingBox.max.x := Max(Result.boundingBox.max.x, v2.x);
        Result.boundingBox.max.y := Max(Result.boundingBox.max.y, v2.y);
        Result.boundingBox.max.z := Max(Result.boundingBox.max.z, v2.z);

        if meshData.indices <> nil then
          meshData.indices[idx] := meshData.vertexCount;
        Inc(idx);
        Inc(r3dVertex);
        Inc(meshData.vertexCount);

        // ВЕРШИНА 3
        r3dVertex^.position := v3;
        r3dVertex^.normal := n3;
        r3dVertex^.texcoord := Vector2Create(0, 1);
        r3dVertex^.color := WHITE;
        r3dVertex^.tangent := Vector4Create(0, 0, 0, 1);
        r3dVertex^.boneIds[0] := 0;
        r3dVertex^.boneIds[1] := 0;
        r3dVertex^.boneIds[2] := 0;
        r3dVertex^.boneIds[3] := 0;
        r3dVertex^.weights[0] := 0;
        r3dVertex^.weights[1] := 0;
        r3dVertex^.weights[2] := 0;
        r3dVertex^.weights[3] := 0;

        Result.boundingBox.min.x := Min(Result.boundingBox.min.x, v3.x);
        Result.boundingBox.min.y := Min(Result.boundingBox.min.y, v3.y);
        Result.boundingBox.min.z := Min(Result.boundingBox.min.z, v3.z);
        Result.boundingBox.max.x := Max(Result.boundingBox.max.x, v3.x);
        Result.boundingBox.max.y := Max(Result.boundingBox.max.y, v3.y);
        Result.boundingBox.max.z := Max(Result.boundingBox.max.z, v3.z);

        if meshData.indices <> nil then
          meshData.indices[idx] := meshData.vertexCount;
        Inc(idx);
        Inc(r3dVertex);
        Inc(meshData.vertexCount);

        // Увеличиваем счетчик индексов
        meshData.indexCount := meshData.indexCount + 3;
      end;
    end
    else
    // Вариант 2: если нет индексов
    begin
      // Просто копируем все вершины
      for j := 0 to model.meshes[i].vertexCount - 1 do
      begin
        r3dVertex^.position := vertices[j];

        if normals <> nil then
          r3dVertex^.normal := normals[j]
        else
          r3dVertex^.normal := Vector3Create(0, 1, 0);

        r3dVertex^.texcoord := Vector2Create(0, 0);
        r3dVertex^.color := WHITE;
        r3dVertex^.tangent := Vector4Create(1, 0, 0, 1);
        r3dVertex^.boneIds[0] := 0;
        r3dVertex^.boneIds[1] := 0;
        r3dVertex^.boneIds[2] := 0;
        r3dVertex^.boneIds[3] := 0;
        r3dVertex^.weights[0] := 0;
        r3dVertex^.weights[1] := 0;
        r3dVertex^.weights[2] := 0;
        r3dVertex^.weights[3] := 0;

        // Обновляем bounding box
        Result.boundingBox.min.x := Min(Result.boundingBox.min.x, vertices[j].x);
        Result.boundingBox.min.y := Min(Result.boundingBox.min.y, vertices[j].y);
        Result.boundingBox.min.z := Min(Result.boundingBox.min.z, vertices[j].z);
        Result.boundingBox.max.x := Max(Result.boundingBox.max.x, vertices[j].x);
        Result.boundingBox.max.y := Max(Result.boundingBox.max.y, vertices[j].y);
        Result.boundingBox.max.z := Max(Result.boundingBox.max.z, vertices[j].z);

        if meshData.indices <> nil then
        begin
          meshData.indices[idx] := meshData.vertexCount;
          Inc(idx);
          Inc(meshData.indexCount);
        end;

        Inc(r3dVertex);
        Inc(meshData.vertexCount);
      end;
    end;
  end;

  // Проверяем, что все вершины и индексы были скопированы
  WriteLn('INFO: ENHANCED: Copied ', meshData.vertexCount, ' vertices and ', meshData.indexCount, ' indices');

  // Генерируем нормали и тангенты если нужно
  if (meshData.vertexCount > 0) and (meshData.indexCount > 0) then
  begin
    WriteLn('INFO: ENHANCED: Generating normals and tangents...');
    R3D_GenMeshDataNormals(@meshData, R3D_PRIMITIVE_TRIANGLE_STRIP);  // R3D_PRIMITIVE_TRIANGLE
    R3D_GenMeshDataTangents(@meshData, R3D_PRIMITIVE_TRIANGLE_STRIP);// Strip дает лучший результат
  end;

  // Заполняем результат
  Result.meshData := meshData;
  Result.center := GetBoxCenter(Result.boundingBox);
  Result.radius := Vector3Distance(Result.boundingBox.min, Result.boundingBox.max) / 2.0;
  Result.isValid := True;

  WriteLn('INFO: ENHANCED: Enhanced collider created successfully with ',
          meshData.vertexCount, ' vertices and ', meshData.indexCount, ' indices');
end;

function GetScaleEnhancedCollider(scale: Single; collider: TEnhancedCollider): TEnhancedCollider;
var
  i: Integer;
  scaledVertex: PR3D_Vertex;
  originalVertex: PR3D_Vertex;
begin
  // Инициализация результата
  Result.meshData := Default(TR3D_MeshData);
  Result.boundingBox.min := Vector3Create(9999, 9999, 9999);
  Result.boundingBox.max := Vector3Create(-9999, -9999, -9999);
  Result.isValid := False;

  // Проверка валидности исходного коллайдера
  if not collider.isValid then
  begin
    WriteLn('ERROR: GetScaleEnhancedCollider: Source collider is not valid');
    Exit;
  end;

  if (collider.meshData.vertexCount = 0) or (collider.meshData.vertices = nil) then
  begin
    WriteLn('ERROR: GetScaleEnhancedCollider: Source collider has no vertices');
    Exit;
  end;

  WriteLn('INFO: Scaling enhanced collider with scale = ', scale:0:3);
  WriteLn('INFO: Source has ', collider.meshData.vertexCount, ' vertices and ',
          collider.meshData.indexCount, ' indices');

  // Копируем capacity из исходного
  Result.meshData.vertexCapacity := collider.meshData.vertexCount;
  Result.meshData.indexCapacity := collider.meshData.indexCount;
  Result.meshData.vertexCount := collider.meshData.vertexCount;
  Result.meshData.indexCount := collider.meshData.indexCount;

  // Выделяем память для вершин
  if Result.meshData.vertexCount > 0 then
    GetMem(Result.meshData.vertices, Result.meshData.vertexCount * SizeOf(TR3D_Vertex));

  // Выделяем память для индексов
  if Result.meshData.indexCount > 0 then
    GetMem(Result.meshData.indices, Result.meshData.indexCount * SizeOf(UInt32));

  // Проверяем выделение памяти
  if (Result.meshData.vertexCount > 0) and (Result.meshData.vertices = nil) then
  begin
    WriteLn('ERROR: GetScaleEnhancedCollider: Failed to allocate vertex memory');
    if Result.meshData.indices <> nil then
      FreeMem(Result.meshData.indices);
    Exit;
  end;

  if (Result.meshData.indexCount > 0) and (Result.meshData.indices = nil) then
  begin
    WriteLn('ERROR: GetScaleEnhancedCollider: Failed to allocate index memory');
    if Result.meshData.vertices <> nil then
      FreeMem(Result.meshData.vertices);
    Exit;
  end;

  // Масштабируем вершины
  originalVertex := collider.meshData.vertices;
  scaledVertex := Result.meshData.vertices;

  for i := 0 to collider.meshData.vertexCount - 1 do
  begin
    // Масштабируем позицию
    scaledVertex^.position := Vector3Scale(originalVertex^.position, scale);

    // Нормали остаются без изменений (направление не меняется при масштабировании)
    scaledVertex^.normal := originalVertex^.normal;

    // Копируем остальные атрибуты
    scaledVertex^.texcoord := originalVertex^.texcoord;
    scaledVertex^.color := originalVertex^.color;
    scaledVertex^.tangent := originalVertex^.tangent;
    scaledVertex^.boneIds[0] := originalVertex^.boneIds[0];
    scaledVertex^.boneIds[1] := originalVertex^.boneIds[1];
    scaledVertex^.boneIds[2] := originalVertex^.boneIds[2];
    scaledVertex^.boneIds[3] := originalVertex^.boneIds[3];
    scaledVertex^.weights[0] := originalVertex^.weights[0];
    scaledVertex^.weights[1] := originalVertex^.weights[1];
    scaledVertex^.weights[2] := originalVertex^.weights[2];
    scaledVertex^.weights[3] := originalVertex^.weights[3];

    // Обновляем bounding box
    Result.boundingBox.min.x := Min(Result.boundingBox.min.x, scaledVertex^.position.x);
    Result.boundingBox.min.y := Min(Result.boundingBox.min.y, scaledVertex^.position.y);
    Result.boundingBox.min.z := Min(Result.boundingBox.min.z, scaledVertex^.position.z);
    Result.boundingBox.max.x := Max(Result.boundingBox.max.x, scaledVertex^.position.x);
    Result.boundingBox.max.y := Max(Result.boundingBox.max.y, scaledVertex^.position.y);
    Result.boundingBox.max.z := Max(Result.boundingBox.max.z, scaledVertex^.position.z);

    Inc(originalVertex);
    Inc(scaledVertex);
  end;

  // Копируем индексы (без изменений)
  if (collider.meshData.indexCount > 0) and (collider.meshData.indices <> nil) then
  begin
    Move(collider.meshData.indices^, Result.meshData.indices^,
         collider.meshData.indexCount * SizeOf(UInt32));
  end;

  // Вычисляем центр и радиус
  Result.center := GetBoxCenter(Result.boundingBox);
  Result.radius := Vector3Distance(Result.boundingBox.min, Result.boundingBox.max) / 2.0;
  Result.isValid := True;

  WriteLn('INFO: Scaled enhanced collider created successfully with ',
          Result.meshData.vertexCount, ' vertices');
  WriteLn('INFO: New bounds: min(', Result.boundingBox.min.x:0:2, ', ',
          Result.boundingBox.min.y:0:2, ', ', Result.boundingBox.min.z:0:2,
          ') max(', Result.boundingBox.max.x:0:2, ', ',
          Result.boundingBox.max.y:0:2, ', ', Result.boundingBox.max.z:0:2, ')');
end;

function EnhancedCollisionCheck(capsule: TR3D_Capsule; var movement: TVector3;
  collider: TEnhancedCollider; transform: TMatrix): TVector3;
var
  capsuleCenter, transformedCenter: TVector3;
  distanceToCenter, combinedRadius: Single;
  collisionNormal: TVector3;
  slideMovement: TVector3;
  movementChanged: Boolean;
begin
  Result := movement;

  if not collider.isValid then Exit;

  // Быстрая проверка по сфере
  capsuleCenter := GetCapsuleCenter(capsule);
  transformedCenter := Vector3Transform(collider.center, transform);

  distanceToCenter := Vector3Distance(capsuleCenter, transformedCenter);
  combinedRadius := collider.radius + capsule.radius + 0.3;

  if distanceToCenter > combinedRadius then Exit;

  // Используем sliding
  slideMovement := R3D_SlideCapsuleMesh(capsule, movement, collider.meshData, transform, @collisionNormal);

  // Проверяем, изменилось ли движение
  movementChanged := false;
  if (abs(slideMovement.x - movement.x) > 0.001) or
     (abs(slideMovement.y - movement.y) > 0.001) or
     (abs(slideMovement.z - movement.z) > 0.001) then
    movementChanged := true;

  // Если движение изменилось и есть нормаль коллизии
  if movementChanged and (Vector3Length(collisionNormal) > 0.5) then
  begin
    // Для статических коллизий (малое движение) добавляем отталкивание
    if Vector3Length(movement) < 0.5 then
    begin
      slideMovement := R3D_SlideCapsuleMesh(capsule, movement, collider.meshData, transform, @collisionNormal);
      slideMovement := Vector3Add(slideMovement,
        Vector3Scale(Vector3Normalize(collisionNormal), 0.1));
    end;
  end;

  Result := slideMovement;
end;

function EnhancedGroundedCheck(capsule: TR3D_Capsule;
  collider: TEnhancedCollider; transform: TMatrix): Boolean;
var
  capsuleBottom: TVector3;
  ray: TRay;
  hitInfo: TRayCollision;
  capsuleCenter, transformedCenter: TVector3;
  distanceToCenter, combinedRadius: Single;
begin
  Result := False;

  if not collider.isValid then Exit;

  // Быстрая проверка по сфере
  capsuleCenter := GetCapsuleCenter(capsule);
  transformedCenter := Vector3Transform(collider.center, transform);

  distanceToCenter := Vector3Distance(capsuleCenter, transformedCenter);
  combinedRadius := collider.radius + capsule.radius + 2.0;

  if distanceToCenter > combinedRadius then Exit;

  // Детальная проверка рейкастингом
  capsuleBottom := GetCapsuleCenter(capsule);
  capsuleBottom.y := capsuleBottom.y - capsule.radius - 0.1;

  ray.position := capsuleBottom;
  ray.direction := Vector3Create(0, -1, 0);

  hitInfo := R3D_RaycastMesh(ray, collider.meshData, transform);

  if hitInfo.hit then
    Result := hitInfo.distance <= 1.0;
end;

function GetBoxCenter(box: TBoundingBox): TVector3;
begin
  Result := Vector3Scale(Vector3Add(box.min, box.max), 0.5);
end;

function GetCapsuleCenter(capsule: TR3D_Capsule): TVector3;
begin
  Result := Vector3Scale(Vector3Add(capsule.start, capsule.end_), 0.5);
end;

// Функция для создания матрицы из позиции и направления
function CreateMatrixFromPositionAndDirection(const Pos, Dir: TVector3): TMatrix;
var
  up, right, forward_: TVector3;
begin
  // Нормализуем направление (ось Z)
  forward_ := Vector3Normalize(Dir);

  // Создаем временный up вектор (если forward почти вертикальный, используем другой up)
  if (abs(forward_.y) > 0.99) then
    up := Vector3Create(0, 0, 1)
  else
    up := Vector3Create(0, 1, 0);

  // Вычисляем right вектор (ось X)
  right := Vector3Normalize(Vector3CrossProduct(up, forward_));

  // Пересчитываем up вектор (ось Y) для ортогональности
  up := Vector3Normalize(Vector3CrossProduct(forward_, right));

  // Создаем матрицу
  Result := MatrixIdentity();

  // Заполняем оси
  Result.m0 := right.x;    Result.m4 := up.x;    Result.m8 := forward_.x;    Result.m12 := Pos.x;
  Result.m1 := right.y;    Result.m5 := up.y;    Result.m9 := forward_.y;    Result.m13 := Pos.y;
  Result.m2 := right.z;    Result.m6 := up.z;    Result.m10 := forward_.z;   Result.m14 := Pos.z;
  Result.m3 := 0;          Result.m7 := 0;       Result.m11 := 0;            Result.m15 := 1;
end;

end.
