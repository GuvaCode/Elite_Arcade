unit EnhancedBVH;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, r3d,
  raylib, raymath, Math;

type
  // AABB для BVH
  TAABB = record
    min, max: TVector3;
  end;

  // Узел BVH
  TBVHNode = record
    aabb: TAABB;
    leftChild: Integer;
    rightChild: Integer;
    firstTri: Integer;
    triCount: Integer;
  end;

  PEnhancedCollider = ^TEnhancedCollider;
  TEnhancedCollider = record
    meshData: TR3D_MeshData;
    boundingBox: TBoundingBox;
    center: TVector3;
    radius: Single;
    isValid: Boolean;
    // BVH данные
    nodes: array of TBVHNode;
    rootNode: Integer;
  end;

// Создание коллайдера из модели raylib
function CreateEnhancedColliderFromModel(model: TModel): TEnhancedCollider;

// Создание коллайдера из R3D модели
function CreateEnhancedColliderFromR3DModel(const model: TR3D_Model): TEnhancedCollider;

// Создание масштабированной копии коллайдера
function GetScaleEnhancedCollider(scale: Single; const collider: TEnhancedCollider): TEnhancedCollider;

// Проверка коллизии капсулы с мешем
function EnhancedCollisionCheck(capsule: TR3D_Capsule; var movement: TVector3;
  const collider: TEnhancedCollider; const transform: TMatrix): TVector3;

// Проверка grounded
function EnhancedGroundedCheck(capsule: TR3D_Capsule; const collider: TEnhancedCollider;
  const transform: TMatrix): Boolean;

// Освобождение коллайдера
procedure FreeEnhancedCollider(var collider: TEnhancedCollider);

// Вспомогательные функции
function GetBoxCenter(const box: TBoundingBox): TVector3;
function GetCapsuleCenter(const capsule: TR3D_Capsule): TVector3;
function CreateMatrixFromPositionAndDirection(const Pos, Dir: TVector3): TMatrix;

implementation

// ========== ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ДЛЯ BVH ==========

function Min3(a, b, c: Single): Single; inline;
begin
  Result := a;
  if b < Result then Result := b;
  if c < Result then Result := c;
end;

function Max3(a, b, c: Single): Single; inline;
begin
  Result := a;
  if b > Result then Result := b;
  if c > Result then Result := c;
end;

function GetTriangleCenter(const collider: TEnhancedCollider; triIdx: Integer): TVector3;
var
  v0, v1, v2: TVector3;
begin
  v0 := collider.meshData.vertices[collider.meshData.indices[triIdx * 3]].position;
  v1 := collider.meshData.vertices[collider.meshData.indices[triIdx * 3 + 1]].position;
  v2 := collider.meshData.vertices[collider.meshData.indices[triIdx * 3 + 2]].position;
  Result.x := (v0.x + v1.x + v2.x) / 3;
  Result.y := (v0.y + v1.y + v2.y) / 3;
  Result.z := (v0.z + v1.z + v2.z) / 3;
end;

function GetTriangleAABB(const collider: TEnhancedCollider; triIdx: Integer): TAABB;
var
  v0, v1, v2: TVector3;
begin
  v0 := collider.meshData.vertices[collider.meshData.indices[triIdx * 3]].position;
  v1 := collider.meshData.vertices[collider.meshData.indices[triIdx * 3 + 1]].position;
  v2 := collider.meshData.vertices[collider.meshData.indices[triIdx * 3 + 2]].position;

  Result.min.x := Min3(v0.x, v1.x, v2.x);
  Result.min.y := Min3(v0.y, v1.y, v2.y);
  Result.min.z := Min3(v0.z, v1.z, v2.z);

  Result.max.x := Max3(v0.x, v1.x, v2.x);
  Result.max.y := Max3(v0.y, v1.y, v2.y);
  Result.max.z := Max3(v0.z, v1.z, v2.z);
end;

function GetLongestAxis(const aabb: TAABB): Integer;
var
  sizeX, sizeY, sizeZ: Single;
begin
  sizeX := aabb.max.x - aabb.min.x;
  sizeY := aabb.max.y - aabb.min.y;
  sizeZ := aabb.max.z - aabb.min.z;

  if (sizeX >= sizeY) and (sizeX >= sizeZ) then
    Result := 0  // X axis
  else if sizeY >= sizeZ then
    Result := 1  // Y axis
  else
    Result := 2; // Z axis
end;

function GetVectorComponent(const v: TVector3; axis: Integer): Single; inline;
begin
  case axis of
    0: Result := v.x;
    1: Result := v.y;
    2: Result := v.z;
    else Result := 0;
  end;
end;

// Рекурсивное построение BVH
procedure BuildBVH(var collider: TEnhancedCollider; nodeIdx: Integer;
                   const triIndices: array of Integer; depth: Integer = 0);
var
  i: Integer;
  center: TVector3;
  aabb: TAABB;
  leftTris, rightTris: array of Integer;
  axis: Integer;
  splitPos, centerComponent: Single;
  leftCount, rightCount: Integer;
begin
  if Length(triIndices) <= 4 then  // Лист - мало треугольников
  begin
    collider.nodes[nodeIdx].leftChild := -1;
    collider.nodes[nodeIdx].rightChild := -1;
    if Length(triIndices) > 0 then
      collider.nodes[nodeIdx].firstTri := triIndices[0]
    else
      collider.nodes[nodeIdx].firstTri := -1;
    collider.nodes[nodeIdx].triCount := Length(triIndices);
    Exit;
  end;

  // Вычисляем AABB для всех треугольников узла
  aabb.min := Vector3Create(Infinity, Infinity, Infinity);
  aabb.max := Vector3Create(-Infinity, -Infinity, -Infinity);

  for i := 0 to Length(triIndices) - 1 do
  begin
    center := GetTriangleCenter(collider, triIndices[i]);
    if center.x < aabb.min.x then aabb.min.x := center.x;
    if center.y < aabb.min.y then aabb.min.y := center.y;
    if center.z < aabb.min.z then aabb.min.z := center.z;
    if center.x > aabb.max.x then aabb.max.x := center.x;
    if center.y > aabb.max.y then aabb.max.y := center.y;
    if center.z > aabb.max.z then aabb.max.z := center.z;
  end;

  collider.nodes[nodeIdx].aabb := aabb;

  // Выбираем ось для разделения (самая длинная)
  axis := GetLongestAxis(aabb);

  // Получаем позицию разделения (центр AABB по выбранной оси)
  case axis of
    0: splitPos := (aabb.min.x + aabb.max.x) * 0.5;
    1: splitPos := (aabb.min.y + aabb.max.y) * 0.5;
    2: splitPos := (aabb.min.z + aabb.max.z) * 0.5;
    else splitPos := 0;
  end;

  // Разделяем треугольники
  SetLength(leftTris, 0);
  SetLength(rightTris, 0);
  leftCount := 0;
  rightCount := 0;

  for i := 0 to Length(triIndices) - 1 do
  begin
    center := GetTriangleCenter(collider, triIndices[i]);
    centerComponent := GetVectorComponent(center, axis);

    if centerComponent < splitPos then
    begin
      SetLength(leftTris, leftCount + 1);
      leftTris[leftCount] := triIndices[i];
      Inc(leftCount);
    end
    else
    begin
      SetLength(rightTris, rightCount + 1);
      rightTris[rightCount] := triIndices[i];
      Inc(rightCount);
    end;
  end;

  // Если все треугольники ушли в одну сторону, принудительно разделяем пополам
  if (leftCount = 0) or (rightCount = 0) then
  begin
    SetLength(leftTris, 0);
    SetLength(rightTris, 0);
    for i := 0 to Length(triIndices) - 1 do
    begin
      if i < Length(triIndices) div 2 then
      begin
        SetLength(leftTris, Length(leftTris) + 1);
        leftTris[High(leftTris)] := triIndices[i];
      end
      else
      begin
        SetLength(rightTris, Length(rightTris) + 1);
        rightTris[High(rightTris)] := triIndices[i];
      end;
    end;
  end;

  // Создаём дочерние узлы
  collider.nodes[nodeIdx].leftChild := Length(collider.nodes);
  SetLength(collider.nodes, Length(collider.nodes) + 1);
  BuildBVH(collider, collider.nodes[nodeIdx].leftChild, leftTris, depth + 1);

  collider.nodes[nodeIdx].rightChild := Length(collider.nodes);
  SetLength(collider.nodes, Length(collider.nodes) + 1);
  BuildBVH(collider, collider.nodes[nodeIdx].rightChild, rightTris, depth + 1);
end;

// ========== ОСНОВНЫЕ ФУНКЦИИ ==========

function CreateEnhancedColliderFromModel(model: TModel): TEnhancedCollider;
var
  i, j, k, triIdx: Integer;
  totalVertices, totalIndices: Integer;
  srcMesh: PMesh;
  dstVertex: PR3D_Vertex;
  idx: UInt32;
  triIndices: array of Integer;
  v0, v1, v2: TVector3;
  n0, n1, n2: TVector3;
  vertices: PVector3;
  normals: PVector3;
  indices: PWord;
  triangleCount: Integer;
begin
  // Инициализация результата
  Result.meshData := Default(TR3D_MeshData);
  Result.boundingBox.min := Vector3Create(Infinity, Infinity, Infinity);
  Result.boundingBox.max := Vector3Create(-Infinity, -Infinity, -Infinity);
  Result.isValid := False;
  Result.nodes := nil;
  Result.rootNode := -1;

  // Проверка наличия мешей
  if model.meshCount = 0 then
  begin
    // // Writeln('ERROR: CreateEnhancedColliderFromModel: Model has no meshes');
    Exit;
  end;

  // // Writeln('INFO: CreateEnhancedColliderFromModel: Model has ', model.meshCount, ' meshes');

  // ПРЕДВАРИТЕЛЬНЫЙ ПРОСЧЕТ
  totalVertices := 0;
  totalIndices := 0;

  for i := 0 to model.meshCount - 1 do
  begin
    srcMesh := @model.meshes[i];
    triangleCount := srcMesh^.triangleCount;
    totalIndices := totalIndices + triangleCount * 3;
    totalVertices := totalVertices + triangleCount * 3;
  end;

  if totalVertices = 0 then
  begin
    // // Writeln('ERROR: CreateEnhancedColliderFromModel: No vertices found');
    Exit;
  end;

  // // Writeln('INFO: CreateEnhancedColliderFromModel: Total vertices: ', totalVertices,
   //       ', indices: ', totalIndices);

  // Выделяем память под meshData
  Result.meshData.vertexCapacity := totalVertices;
  Result.meshData.indexCapacity := totalIndices;
  Result.meshData.vertexCount := totalVertices;
  Result.meshData.indexCount := totalIndices;

  GetMem(Result.meshData.vertices, totalVertices * SizeOf(TR3D_Vertex));
  GetMem(Result.meshData.indices, totalIndices * SizeOf(UInt32));

  if (Result.meshData.vertices = nil) or (Result.meshData.indices = nil) then
  begin
    // // Writeln('ERROR: CreateEnhancedColliderFromModel: Failed to allocate memory');
    if Result.meshData.vertices <> nil then FreeMem(Result.meshData.vertices);
    if Result.meshData.indices <> nil then FreeMem(Result.meshData.indices);
    Exit;
  end;

  // ВЫДЕЛЯЕМ ПАМЯТЬ ПОД МАССИВ ИНДЕКСОВ ТРЕУГОЛЬНИКОВ
  SetLength(triIndices, totalIndices div 3);

  // Копируем данные из всех мешей
  dstVertex := Result.meshData.vertices;
  idx := 0;
  triIdx := 0;

  for i := 0 to model.meshCount - 1 do
  begin
    srcMesh := @model.meshes[i];
    vertices := PVector3(srcMesh^.vertices);
    normals := PVector3(srcMesh^.normals);
    indices := srcMesh^.indices;
    triangleCount := srcMesh^.triangleCount;

    if vertices = nil then Continue;

    for j := 0 to triangleCount - 1 do
    begin
      k := j * 3;

      if indices <> nil then
      begin
        v0 := vertices[indices[k]];
        v1 := vertices[indices[k + 1]];
        v2 := vertices[indices[k + 2]];

        if normals <> nil then
        begin
          n0 := normals[indices[k]];
          n1 := normals[indices[k + 1]];
          n2 := normals[indices[k + 2]];
        end
        else
        begin
          n0 := Vector3Create(0, 0, 0);
          n1 := Vector3Create(0, 0, 0);
          n2 := Vector3Create(0, 0, 0);
        end;
      end
      else
      begin
        v0 := vertices[j * 3];
        v1 := vertices[j * 3 + 1];
        v2 := vertices[j * 3 + 2];
        n0 := Vector3Create(0, 0, 0);
        n1 := Vector3Create(0, 0, 0);
        n2 := Vector3Create(0, 0, 0);
      end;

      // Сохраняем индекс треугольника для BVH
      triIndices[triIdx] := triIdx;
      Inc(triIdx);

      // Вершина 0
      dstVertex^.position := v0;
      R3D_PackNormal(@dstVertex^.normal[0], n0);
      R3D_PackTexCoord(@dstVertex^.texcoord[0], Vector2Create(0, 0));
      dstVertex^.color := WHITE;
      R3D_PackTangent(@dstVertex^.tangent[0], Vector4Create(0, 0, 0, 1));
      FillChar(dstVertex^.boneIndices, SizeOf(dstVertex^.boneIndices), 0);
      FillChar(dstVertex^.boneWeights, SizeOf(dstVertex^.boneWeights), 0);

      // Обновляем bounding box
      Result.boundingBox.min.x := Min(Result.boundingBox.min.x, v0.x);
      Result.boundingBox.min.y := Min(Result.boundingBox.min.y, v0.y);
      Result.boundingBox.min.z := Min(Result.boundingBox.min.z, v0.z);
      Result.boundingBox.max.x := Max(Result.boundingBox.max.x, v0.x);
      Result.boundingBox.max.y := Max(Result.boundingBox.max.y, v0.y);
      Result.boundingBox.max.z := Max(Result.boundingBox.max.z, v0.z);

      Result.meshData.indices[idx] := (dstVertex - Result.meshData.vertices);
      Inc(idx);
      Inc(dstVertex);

      // Вершина 1
      dstVertex^.position := v1;
      R3D_PackNormal(@dstVertex^.normal[0], n1);
      R3D_PackTexCoord(@dstVertex^.texcoord[0], Vector2Create(1, 0));
      dstVertex^.color := WHITE;
      R3D_PackTangent(@dstVertex^.tangent[0], Vector4Create(0, 0, 0, 1));
      FillChar(dstVertex^.boneIndices, SizeOf(dstVertex^.boneIndices), 0);
      FillChar(dstVertex^.boneWeights, SizeOf(dstVertex^.boneWeights), 0);

      Result.boundingBox.min.x := Min(Result.boundingBox.min.x, v1.x);
      Result.boundingBox.min.y := Min(Result.boundingBox.min.y, v1.y);
      Result.boundingBox.min.z := Min(Result.boundingBox.min.z, v1.z);
      Result.boundingBox.max.x := Max(Result.boundingBox.max.x, v1.x);
      Result.boundingBox.max.y := Max(Result.boundingBox.max.y, v1.y);
      Result.boundingBox.max.z := Max(Result.boundingBox.max.z, v1.z);

      Result.meshData.indices[idx] := (dstVertex - Result.meshData.vertices);
      Inc(idx);
      Inc(dstVertex);

      // Вершина 2
      dstVertex^.position := v2;
      R3D_PackNormal(@dstVertex^.normal[0], n2);
      R3D_PackTexCoord(@dstVertex^.texcoord[0], Vector2Create(0, 1));
      dstVertex^.color := WHITE;
      R3D_PackTangent(@dstVertex^.tangent[0], Vector4Create(0, 0, 0, 1));
      FillChar(dstVertex^.boneIndices, SizeOf(dstVertex^.boneIndices), 0);
      FillChar(dstVertex^.boneWeights, SizeOf(dstVertex^.boneWeights), 0);

      Result.boundingBox.min.x := Min(Result.boundingBox.min.x, v2.x);
      Result.boundingBox.min.y := Min(Result.boundingBox.min.y, v2.y);
      Result.boundingBox.min.z := Min(Result.boundingBox.min.z, v2.z);
      Result.boundingBox.max.x := Max(Result.boundingBox.max.x, v2.x);
      Result.boundingBox.max.y := Max(Result.boundingBox.max.y, v2.y);
      Result.boundingBox.max.z := Max(Result.boundingBox.max.z, v2.z);

      Result.meshData.indices[idx] := (dstVertex - Result.meshData.vertices);
      Inc(idx);
      Inc(dstVertex);
    end;
  end;

  // // Writeln('INFO: CreateEnhancedColliderFromModel: Copied ', Result.meshData.vertexCount,
  //        ' vertices and ', Result.meshData.indexCount, ' indices');

  // Генерируем нормали и тангенты если нужно
  if Result.meshData.indexCount > 0 then
  begin
    // // Writeln('INFO: CreateEnhancedColliderFromModel: Generating normals and tangents...');
    R3D_GenMeshDataNormals(@Result.meshData, R3D_PRIMITIVE_TRIANGLES);
    R3D_GenMeshDataTangents(@Result.meshData, R3D_PRIMITIVE_TRIANGLES);
  end;

  // Строим BVH
  // // Writeln('INFO: CreateEnhancedColliderFromModel: Building BVH for ',
 //         Length(triIndices), ' triangles...');
  SetLength(Result.nodes, 1);
  Result.rootNode := 0;
  BuildBVH(Result, 0, triIndices);
  // // Writeln('INFO: CreateEnhancedColliderFromModel: BVH built with ',
  //        Length(Result.nodes), ' nodes');

  // Заполняем результат
  Result.center := GetBoxCenter(Result.boundingBox);
  Result.radius := Vector3Distance(Result.boundingBox.min, Result.boundingBox.max) * 0.5;
  Result.isValid := True;

  // // Writeln('INFO: CreateEnhancedColliderFromModel: Enhanced collider created successfully');
end;

function CreateEnhancedColliderFromR3DModel(const model: TR3D_Model): TEnhancedCollider;
var
  i, j, triIdx: Integer;
  totalVertices, totalIndices: Integer;
  srcMeshData: PR3D_MeshData;
  dstVertex: PR3D_Vertex;
  idx: UInt32;
  triIndices: array of Integer;
  v0, v1, v2: TVector3;
begin
  // Инициализация результата
  Result.meshData := Default(TR3D_MeshData);
  Result.boundingBox.min := Vector3Create(Infinity, Infinity, Infinity);
  Result.boundingBox.max := Vector3Create(-Infinity, -Infinity, -Infinity);
  Result.isValid := False;
  Result.nodes := nil;
  Result.rootNode := -1;

  // Проверка наличия мешей
  if model.meshCount = 0 then
  begin
    // // Writeln('ERROR: CreateEnhancedColliderFromR3DModel: Model has no meshes');
    Exit;
  end;

  // Проверка наличия meshData
  if model.meshData = nil then
  begin
    // // Writeln('ERROR: CreateEnhancedColliderFromR3DModel: Model has no mesh data');
    Exit;
  end;

  srcMeshData := model.meshData;

  if srcMeshData^.vertices = nil then
  begin
    // // Writeln('ERROR: CreateEnhancedColliderFromR3DModel: Mesh has no vertices');
    Exit;
  end;

  totalVertices := srcMeshData^.vertexCount;
  totalIndices := srcMeshData^.indexCount;

  if totalVertices = 0 then
  begin
    // // Writeln('ERROR: CreateEnhancedColliderFromR3DModel: No vertices found');
    Exit;
  end;

  // ВЫДЕЛЯЕМ ПАМЯТЬ ПОД meshData КОЛЛАЙДЕРА
  Result.meshData.vertexCapacity := totalVertices;
  Result.meshData.indexCapacity := totalIndices;
  Result.meshData.vertexCount := totalVertices;
  Result.meshData.indexCount := totalIndices;

  GetMem(Result.meshData.vertices, totalVertices * SizeOf(TR3D_Vertex));
  GetMem(Result.meshData.indices, totalIndices * SizeOf(UInt32));

  if (Result.meshData.vertices = nil) or (Result.meshData.indices = nil) then
  begin
    // // Writeln('ERROR: CreateEnhancedColliderFromR3DModel: Failed to allocate memory');
    if Result.meshData.vertices <> nil then FreeMem(Result.meshData.vertices);
    if Result.meshData.indices <> nil then FreeMem(Result.meshData.indices);
    Exit;
  end;

  // Копируем вершины и индексы
  Move(srcMeshData^.vertices^, Result.meshData.vertices^, totalVertices * SizeOf(TR3D_Vertex));
  Move(srcMeshData^.indices^, Result.meshData.indices^, totalIndices * SizeOf(UInt32));

  // Вычисляем bounding box
  for i := 0 to totalVertices - 1 do
  begin
    Result.boundingBox.min.x := Min(Result.boundingBox.min.x, Result.meshData.vertices[i].position.x);
    Result.boundingBox.min.y := Min(Result.boundingBox.min.y, Result.meshData.vertices[i].position.y);
    Result.boundingBox.min.z := Min(Result.boundingBox.min.z, Result.meshData.vertices[i].position.z);
    Result.boundingBox.max.x := Max(Result.boundingBox.max.x, Result.meshData.vertices[i].position.x);
    Result.boundingBox.max.y := Max(Result.boundingBox.max.y, Result.meshData.vertices[i].position.y);
    Result.boundingBox.max.z := Max(Result.boundingBox.max.z, Result.meshData.vertices[i].position.z);
  end;

  // ВЫДЕЛЯЕМ МАССИВ ДЛЯ BVH
  SetLength(triIndices, totalIndices div 3);
  for i := 0 to Length(triIndices) - 1 do
    triIndices[i] := i;

  // СТРОИМ BVH
  SetLength(Result.nodes, 1);
  Result.rootNode := 0;
  BuildBVH(Result, 0, triIndices);

  // ЗАПОЛНЯЕМ ОСТАЛЬНЫЕ ПОЛЯ
  Result.center := GetBoxCenter(Result.boundingBox);
  Result.radius := Vector3Distance(Result.boundingBox.min, Result.boundingBox.max) * 0.5;
  Result.isValid := True;

  // // Writeln('INFO: CreateEnhancedColliderFromR3DModel: Successfully created collider with ',
  //        Result.meshData.vertexCount, ' vertices');
end;

function GetScaleEnhancedCollider(scale: Single; const collider: TEnhancedCollider): TEnhancedCollider;
var
  i: Integer;
  srcVertex, dstVertex: PR3D_Vertex;
  triIndices: array of Integer;  // <-- ДОБАВИТЬ ЭТУ СТРОКУ
begin
  // Инициализация результата
  Result.meshData := Default(TR3D_MeshData);
  Result.boundingBox.min := Vector3Create(Infinity, Infinity, Infinity);
  Result.boundingBox.max := Vector3Create(-Infinity, -Infinity, -Infinity);
  Result.isValid := False;
  Result.nodes := nil;
  Result.rootNode := -1;

  if not collider.isValid then
  begin
    // // Writeln('ERROR: GetScaleEnhancedCollider: Source collider is not valid');
    Exit;
  end;

  if collider.meshData.vertexCount = 0 then
  begin
    // // Writeln('ERROR: GetScaleEnhancedCollider: Source collider has no vertices');
    Exit;
  end;

  // // Writeln('INFO: GetScaleEnhancedCollider: Scale = ', scale:0:3);

  // Копируем структуру meshData
  Result.meshData.vertexCapacity := collider.meshData.vertexCount;
  Result.meshData.indexCapacity := collider.meshData.indexCount;
  Result.meshData.vertexCount := collider.meshData.vertexCount;
  Result.meshData.indexCount := collider.meshData.indexCount;

  // Выделяем память
  GetMem(Result.meshData.vertices, Result.meshData.vertexCount * SizeOf(TR3D_Vertex));
  GetMem(Result.meshData.indices, Result.meshData.indexCount * SizeOf(UInt32));

  if (Result.meshData.vertices = nil) or (Result.meshData.indices = nil) then
  begin
    // // Writeln('ERROR: GetScaleEnhancedCollider: Failed to allocate memory');
    if Result.meshData.vertices <> nil then FreeMem(Result.meshData.vertices);
    if Result.meshData.indices <> nil then FreeMem(Result.meshData.indices);
    Exit;
  end;

  // Копируем и масштабируем вершины
  srcVertex := collider.meshData.vertices;
  dstVertex := Result.meshData.vertices;

  for i := 0 to collider.meshData.vertexCount - 1 do
  begin
    // Масштабируем позицию
    dstVertex^.position := Vector3Scale(srcVertex^.position, scale);

    // Копируем остальные атрибуты
    dstVertex^.normal[0] := srcVertex^.normal[0];
    dstVertex^.normal[1] := srcVertex^.normal[1];
    dstVertex^.normal[2] := srcVertex^.normal[2];
    dstVertex^.normal[3] := srcVertex^.normal[3];

    dstVertex^.texcoord[0] := srcVertex^.texcoord[0];
    dstVertex^.texcoord[1] := srcVertex^.texcoord[1];

    dstVertex^.color := srcVertex^.color;

    dstVertex^.tangent[0] := srcVertex^.tangent[0];
    dstVertex^.tangent[1] := srcVertex^.tangent[1];
    dstVertex^.tangent[2] := srcVertex^.tangent[2];
    dstVertex^.tangent[3] := srcVertex^.tangent[3];

    dstVertex^.boneIndices[0] := srcVertex^.boneIndices[0];
    dstVertex^.boneIndices[1] := srcVertex^.boneIndices[1];
    dstVertex^.boneIndices[2] := srcVertex^.boneIndices[2];
    dstVertex^.boneIndices[3] := srcVertex^.boneIndices[3];

    dstVertex^.boneWeights[0] := srcVertex^.boneWeights[0];
    dstVertex^.boneWeights[1] := srcVertex^.boneWeights[1];
    dstVertex^.boneWeights[2] := srcVertex^.boneWeights[2];
    dstVertex^.boneWeights[3] := srcVertex^.boneWeights[3];

    // Обновляем bounding box
    Result.boundingBox.min.x := Min(Result.boundingBox.min.x, dstVertex^.position.x);
    Result.boundingBox.min.y := Min(Result.boundingBox.min.y, dstVertex^.position.y);
    Result.boundingBox.min.z := Min(Result.boundingBox.min.z, dstVertex^.position.z);
    Result.boundingBox.max.x := Max(Result.boundingBox.max.x, dstVertex^.position.x);
    Result.boundingBox.max.y := Max(Result.boundingBox.max.y, dstVertex^.position.y);
    Result.boundingBox.max.z := Max(Result.boundingBox.max.z, dstVertex^.position.z);

    Inc(srcVertex);
    Inc(dstVertex);
  end;

  // Копируем индексы (без изменений)
  Move(collider.meshData.indices^, Result.meshData.indices^,
       collider.meshData.indexCount * SizeOf(UInt32));

  // Для масштабированного коллайдера BVH нужно перестроить
  SetLength(triIndices, Result.meshData.indexCount div 3);
  for i := 0 to Length(triIndices) - 1 do
    triIndices[i] := i;

  SetLength(Result.nodes, 1);
  Result.rootNode := 0;
  BuildBVH(Result, 0, triIndices);

  Result.center := GetBoxCenter(Result.boundingBox);
  Result.radius := Vector3Distance(Result.boundingBox.min, Result.boundingBox.max) * 0.5;
  Result.isValid := True;

  // // Writeln('INFO: GetScaleEnhancedCollider: Created successfully with ',
 //         Result.meshData.vertexCount, ' vertices');
end;

function EnhancedCollisionCheck(capsule: TR3D_Capsule; var movement: TVector3;
  const collider: TEnhancedCollider; const transform: TMatrix): TVector3;
var
  capsuleCenter, transformedCenter: TVector3;
  distanceToCenter, combinedRadius: Single;
  collisionNormal: TVector3;
  slideMovement: TVector3;
begin
  Result := movement;

  if not collider.isValid then Exit;

  // Быстрая проверка по сфере
  capsuleCenter := GetCapsuleCenter(capsule);
  transformedCenter := Vector3Transform(collider.center, transform);

  distanceToCenter := Vector3Distance(capsuleCenter, transformedCenter);
  combinedRadius := collider.radius + capsule.radius + 0.3;

  if distanceToCenter > combinedRadius then Exit;

  // Используем R3D_SlideCapsuleMesh из kinematics
  collisionNormal := Vector3Create(0, 0, 0);
  slideMovement := R3D_SlideCapsuleMesh(capsule, movement, collider.meshData, transform, @collisionNormal);

  // Если есть коллизия и движение очень маленькое, добавляем небольшое отталкивание
  if (Vector3Length(collisionNormal) > 0.5) and (Vector3Length(movement) < 0.5) then
  begin
    slideMovement := Vector3Add(slideMovement,
      Vector3Scale(Vector3Normalize(collisionNormal), 0.05));
  end;

  Result := slideMovement;
end;

function EnhancedGroundedCheck(capsule: TR3D_Capsule; const collider: TEnhancedCollider;
  const transform: TMatrix): Boolean;
var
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

  // Используем R3D_RaycastMesh из shape
  ray.position := GetCapsuleCenter(capsule);
  ray.position.y := ray.position.y - capsule.radius - 0.1;
  ray.direction := Vector3Create(0, -1, 0);

  hitInfo := R3D_RaycastMesh(ray, collider.meshData, transform);

  Result := hitInfo.hit and (hitInfo.distance <= 1.0);
end;

procedure FreeEnhancedCollider(var collider: TEnhancedCollider);
begin
  if collider.meshData.vertices <> nil then
    FreeMem(collider.meshData.vertices);
  if collider.meshData.indices <> nil then
    FreeMem(collider.meshData.indices);

  collider.meshData := Default(TR3D_MeshData);
  collider.nodes := nil;
  collider.isValid := False;
  collider.rootNode := -1;
end;

function GetBoxCenter(const box: TBoundingBox): TVector3;
begin
  Result.x := (box.min.x + box.max.x) * 0.5;
  Result.y := (box.min.y + box.max.y) * 0.5;
  Result.z := (box.min.z + box.max.z) * 0.5;
end;

function GetCapsuleCenter(const capsule: TR3D_Capsule): TVector3;
begin
  Result.x := (capsule.start.x + capsule.end_.x) * 0.5;
  Result.y := (capsule.start.y + capsule.end_.y) * 0.5;
  Result.z := (capsule.start.z + capsule.end_.z) * 0.5;
end;

function CreateMatrixFromPositionAndDirection(const Pos, Dir: TVector3): TMatrix;
var
  up, right, forward_: TVector3;
begin
  forward_ := Vector3Normalize(Dir);

  if abs(forward_.y) > 0.99 then
    up := Vector3Create(0, 0, 1)
  else
    up := Vector3Create(0, 1, 0);

  right := Vector3Normalize(Vector3CrossProduct(up, forward_));
  up := Vector3Normalize(Vector3CrossProduct(forward_, right));

  Result := MatrixIdentity();

  Result.m0 := right.x;    Result.m4 := up.x;    Result.m8 := forward_.x;    Result.m12 := Pos.x;
  Result.m1 := right.y;    Result.m5 := up.y;    Result.m9 := forward_.y;    Result.m13 := Pos.y;
  Result.m2 := right.z;    Result.m6 := up.z;    Result.m10 := forward_.z;   Result.m14 := Pos.z;
  Result.m3 := 0;          Result.m7 := 0;       Result.m11 := 0;            Result.m15 := 1;
end;

end.
