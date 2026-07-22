unit Enhanced;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, r3d,
  raylib, raymath, Math;

type
  TEnhancedCollider = record
    meshData: TR3D_MeshData;
    boundingBox: TBoundingBox;
    center: TVector3;
    radius: Single;
    isValid: Boolean;
    matTranslate: TMatrix;
  end;

function CreateEnhancedColliderFromModel(model: TModel): TEnhancedCollider;
function CreateEnhancedColliderFromR3DModel(const model: TR3D_Model): TEnhancedCollider;
procedure FreeEnhancedCollider(var collider: TEnhancedCollider);

function EnhancedCollisionCheck(capsule: TR3D_Capsule; var movement: TVector3;
  const collider: TEnhancedCollider; const transform: TMatrix): TVector3;

function EnhancedGroundedCheck(capsule: TR3D_Capsule; const collider: TEnhancedCollider;
  const transform: TMatrix): Boolean;

implementation

function CreateEnhancedColliderFromModel(model: TModel): TEnhancedCollider;
var
  i, j, k, idx, triIdx: Integer;
  totalVertices, totalIndices: Integer;
  srcMesh: PMesh;
  dstVertex: PR3D_Vertex;
  v0, v1, v2: TVector3;
  n0, n1, n2: TVector3;
  vertices: PVector3;
  normals: PVector3;
  indices: PWord;
  triangleCount: Integer;
begin
  Result.meshData := Default(TR3D_MeshData);
  Result.boundingBox.min := Vector3Create(Infinity, Infinity, Infinity);
  Result.boundingBox.max := Vector3Create(-Infinity, -Infinity, -Infinity);
  Result.isValid := False;
  Result.matTranslate := MatrixIdentity();

  if model.meshCount = 0 then Exit;

  totalVertices := 0;
  totalIndices := 0;
  for i := 0 to model.meshCount - 1 do
  begin
    srcMesh := @model.meshes[i];
    totalIndices := totalIndices + srcMesh^.triangleCount * 3;
    totalVertices := totalVertices + srcMesh^.triangleCount * 3;
  end;

  if totalVertices = 0 then Exit;

  Result.meshData.vertexCapacity := totalVertices;
  Result.meshData.indexCapacity := totalIndices;
  Result.meshData.vertexCount := totalVertices;
  Result.meshData.indexCount := totalIndices;

  GetMem(Result.meshData.vertices, totalVertices * SizeOf(TR3D_Vertex));
  GetMem(Result.meshData.indices, totalIndices * SizeOf(UInt32));

  if (Result.meshData.vertices = nil) or (Result.meshData.indices = nil) then
  begin
    if Result.meshData.vertices <> nil then FreeMem(Result.meshData.vertices);
    if Result.meshData.indices <> nil then FreeMem(Result.meshData.indices);
    Exit;
  end;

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

      triIdx := idx div 3;

      // Вершина 0
      dstVertex := @PR3D_Vertex(Result.meshData.vertices)[idx];
      dstVertex^.position := v0;
      R3D_PackNormal(@dstVertex^.normal[0], n0);
      R3D_PackTexCoord(@dstVertex^.texcoord[0], Vector2Create(0, 0));
      dstVertex^.color := WHITE;
      R3D_PackTangent(@dstVertex^.tangent[0], Vector4Create(0, 0, 0, 1));
      FillChar(dstVertex^.boneIndices, SizeOf(dstVertex^.boneIndices), 0);
      FillChar(dstVertex^.boneWeights, SizeOf(dstVertex^.boneWeights), 0);
      Result.boundingBox.min.x := Min(Result.boundingBox.min.x, v0.x);
      Result.boundingBox.min.y := Min(Result.boundingBox.min.y, v0.y);
      Result.boundingBox.min.z := Min(Result.boundingBox.min.z, v0.z);
      Result.boundingBox.max.x := Max(Result.boundingBox.max.x, v0.x);
      Result.boundingBox.max.y := Max(Result.boundingBox.max.y, v0.y);
      Result.boundingBox.max.z := Max(Result.boundingBox.max.z, v0.z);
      Result.meshData.indices[idx] := idx;
      Inc(idx);

      // Вершина 1
      dstVertex := @PR3D_Vertex(Result.meshData.vertices)[idx];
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
      Result.meshData.indices[idx] := idx;
      Inc(idx);

      // Вершина 2
      dstVertex := @PR3D_Vertex(Result.meshData.vertices)[idx];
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
      Result.meshData.indices[idx] := idx;
      Inc(idx);
    end;
  end;

  R3D_GenMeshDataNormals(@Result.meshData, R3D_PRIMITIVE_TRIANGLES);
  R3D_GenMeshDataTangents(@Result.meshData, R3D_PRIMITIVE_TRIANGLES);

  Result.center := Vector3Scale(Vector3Add(Result.boundingBox.min, Result.boundingBox.max), 0.5);
  Result.radius := Vector3Distance(Result.boundingBox.min, Result.boundingBox.max) * 0.5;
  Result.isValid := True;
end;

function CreateEnhancedColliderFromR3DModel(const model: TR3D_Model): TEnhancedCollider;
var
  i, j: Integer;
  totalVertices, totalIndices, vertexOffset, indexOffset: Integer;
  srcData: PR3D_MeshData;
begin
  Result.meshData := Default(TR3D_MeshData);
  Result.boundingBox.min := Vector3Create(Infinity, Infinity, Infinity);
  Result.boundingBox.max := Vector3Create(-Infinity, -Infinity, -Infinity);
  Result.isValid := False;
  Result.matTranslate := MatrixIdentity();

  if (model.meshCount = 0) or (model.meshData = nil) then Exit;

  totalVertices := 0;
  totalIndices := 0;
  for i := 0 to model.meshCount - 1 do
  begin
    srcData := @model.meshData[i];
    totalVertices := totalVertices + srcData^.vertexCount;
    totalIndices := totalIndices + srcData^.indexCount;
  end;

  if totalVertices = 0 then Exit;

  Result.meshData.vertexCapacity := totalVertices;
  Result.meshData.indexCapacity := totalIndices;
  Result.meshData.vertexCount := totalVertices;
  Result.meshData.indexCount := totalIndices;

  GetMem(Result.meshData.vertices, totalVertices * SizeOf(TR3D_Vertex));
  GetMem(Result.meshData.indices, totalIndices * SizeOf(UInt32));

  if (Result.meshData.vertices = nil) or (Result.meshData.indices = nil) then
  begin
    if Result.meshData.vertices <> nil then FreeMem(Result.meshData.vertices);
    if Result.meshData.indices <> nil then FreeMem(Result.meshData.indices);
    Exit;
  end;

  vertexOffset := 0;
  indexOffset := 0;
  for i := 0 to model.meshCount - 1 do
  begin
    srcData := @model.meshData[i];
    if srcData^.vertices = nil then Continue;

    Move(srcData^.vertices^, PR3D_Vertex(@PR3D_Vertex(Result.meshData.vertices)[vertexOffset])^,
         srcData^.vertexCount * SizeOf(TR3D_Vertex));

    if (srcData^.indices <> nil) and (srcData^.indexCount > 0) then
    begin
      for j := 0 to srcData^.indexCount - 1 do
        Result.meshData.indices[indexOffset + j] := srcData^.indices[j] + vertexOffset;
      Inc(indexOffset, srcData^.indexCount);
    end
    else
    begin
      for j := 0 to srcData^.vertexCount - 1 do
      begin
        Result.meshData.indices[indexOffset] := vertexOffset + j;
        Inc(indexOffset);
      end;
    end;

    for j := 0 to srcData^.vertexCount - 1 do
    begin
      Result.boundingBox.min.x := Min(Result.boundingBox.min.x, srcData^.vertices[j].position.x);
      Result.boundingBox.min.y := Min(Result.boundingBox.min.y, srcData^.vertices[j].position.y);
      Result.boundingBox.min.z := Min(Result.boundingBox.min.z, srcData^.vertices[j].position.z);
      Result.boundingBox.max.x := Max(Result.boundingBox.max.x, srcData^.vertices[j].position.x);
      Result.boundingBox.max.y := Max(Result.boundingBox.max.y, srcData^.vertices[j].position.y);
      Result.boundingBox.max.z := Max(Result.boundingBox.max.z, srcData^.vertices[j].position.z);
    end;

    Inc(vertexOffset, srcData^.vertexCount);
  end;

  R3D_GenMeshDataNormals(@Result.meshData, R3D_PRIMITIVE_TRIANGLES);
  R3D_GenMeshDataTangents(@Result.meshData, R3D_PRIMITIVE_TRIANGLES);

  Result.center := Vector3Scale(Vector3Add(Result.boundingBox.min, Result.boundingBox.max), 0.5);
  Result.radius := Vector3Distance(Result.boundingBox.min, Result.boundingBox.max) * 0.5;
  Result.isValid := True;
end;

procedure FreeEnhancedCollider(var collider: TEnhancedCollider);
begin
  if collider.meshData.vertices <> nil then
    FreeMem(collider.meshData.vertices);
  if collider.meshData.indices <> nil then
    FreeMem(collider.meshData.indices);
  collider.meshData := Default(TR3D_MeshData);
  collider.isValid := False;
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

  capsuleCenter.x := (capsule.start.x + capsule.end_.x) * 0.5;
  capsuleCenter.y := (capsule.start.y + capsule.end_.y) * 0.5;
  capsuleCenter.z := (capsule.start.z + capsule.end_.z) * 0.5;

  transformedCenter := Vector3Transform(collider.center, transform);

  distanceToCenter := Vector3Distance(capsuleCenter, transformedCenter);
  combinedRadius := collider.radius + capsule.radius + 0.3;

  if distanceToCenter > combinedRadius then Exit;

  collisionNormal := Vector3Create(0, 0, 0);
  slideMovement := R3D_SlideCapsuleMesh(capsule, movement, collider.meshData, transform, @collisionNormal);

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

  capsuleCenter.x := (capsule.start.x + capsule.end_.x) * 0.5;
  capsuleCenter.y := (capsule.start.y + capsule.end_.y) * 0.5;
  capsuleCenter.z := (capsule.start.z + capsule.end_.z) * 0.5;

  transformedCenter := Vector3Transform(collider.center, transform);

  distanceToCenter := Vector3Distance(capsuleCenter, transformedCenter);
  combinedRadius := collider.radius + capsule.radius + 2.0;

  if distanceToCenter > combinedRadius then Exit;

  ray.position := capsuleCenter;
  ray.position.y := ray.position.y - capsule.radius - 0.1;
  ray.direction := Vector3Create(0, -1, 0);

  hitInfo := R3D_RaycastMesh(ray, collider.meshData, transform);

  Result := hitInfo.hit and (hitInfo.distance <= 1.0);
end;

end.
