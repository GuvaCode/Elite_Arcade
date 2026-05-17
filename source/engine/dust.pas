unit Dust;

{$mode ObjFPC}{$H+}

interface

uses
  raylib, raymath, rlgl, DigestMath;

type
    { TSpaceDust }
  // Класс для визуализации космической пыли
  TSpaceDust = class
  private
    FPoints: array of TVector3;  // Массив позиций частиц пыли
    FColors: array of TColorB;    // Массив цветов частиц
    FExtent: Single;              // Размер области с частицами
  public
    // Инициализация с указанием размера области и количества частиц
    constructor Create(Size: single; Count:integer); virtual;
    // Обновление позиций частиц относительно позиции камеры
    procedure UpdateViewPosition(ViewPosition: TVector3);
    // Отрисовка частиц с учетом скорости и опции отрисовки точек
    procedure Draw(ViewPosition, Velocity: TVector3; DrawDots: boolean);
  end;

implementation

{ TSpaceDust }
// Создание космической пыли с заданным размером области и количеством частиц
constructor TSpaceDust.Create(Size: single; Count: integer);
var point: TVector3; color: TColorB; i: integer;
begin
  FExtent := size * 0.5;
  SetLength(FPoints,count);
  SetLength(FColors,count);
  // Генерация случайных частиц
  for i:=0 to count-1 do
  begin
    // Случайная позиция в пределах заданного размера
    point := Vector3Create(
      GetPrettyBadRandomFloat(-FExtent, FExtent),
      GetPrettyBadRandomFloat(-FExtent, FExtent),
      GetPrettyBadRandomFloat(-FExtent, FExtent));
    FPoints[i]:= point;
    // Случайный цвет с оттенками серого
    color := ColorCreate(GetRandomValue(192, 255), GetRandomValue(192, 255), GetRandomValue(192, 255),255);
    Fcolors[i]:= Color;
  end;
end;

// Обновление позиций частиц относительно позиции камеры
procedure TSpaceDust.UpdateViewPosition(ViewPosition: TVector3);
var size:single; i: integer;
begin
  size := FExtent * 2;
  for i:=0 to Length(FPoints) -1 do
  begin
    // "Бесконечное" пространство - частицы переходят на противоположную сторону
    if (FPoints[i].x > viewPosition.x + FExtent) then FPoints[i].x -= size;
    if (FPoints[i].x < viewPosition.x - FExtent) then FPoints[i].x += size;
    if (FPoints[i].y > viewPosition.y + FExtent) then FPoints[i].y -= size;
    if (FPoints[i].y < viewPosition.y - FExtent) then FPoints[i].y += size;
    if (FPoints[i].z > viewPosition.z + FExtent) then FPoints[i].z -= size;
    if (FPoints[i].z < viewPosition.z - FExtent) then FPoints[i].z += size;
  end;
end;

// Отрисовка космической пыли
procedure TSpaceDust.Draw(ViewPosition, Velocity: TVector3; DrawDots: boolean);
var i, farAlpha: integer;  distance, farLerp, cubeSize: single;
begin
  BeginBlendMode(BLEND_ADDITIVE);
  for i:=0 to Length(FPoints) -1 do
  begin
    // Расчет затухания в зависимости от расстояния
    distance := Vector3Distance(viewPosition, FPoints[i]);
    farLerp := Clamp(Normalize(distance, FExtent * 0.9, FExtent), 0, 1);
    farAlpha := round(Lerp(255, 0, farLerp));
    cubeSize := 0.01;
    // Отрисовка частиц (точек или линий)
    if (drawDots) then
    DrawSphereEx(FPoints[i], cubeSize, 2, 2, ColorCreate(FColors[i].r, FColors[i].g, FColors[i].b, farAlpha));
    // Отрисовка линий, показывающих движение
    DrawLine3D(Vector3Add(FPoints[i], Vector3Scale(velocity, 0.01)),
    FPoints[i], ColorCreate(FColors[i].r, FColors[i].g, FColors[i].b, farAlpha));
  end;
  rlDrawRenderBatchActive();
  EndBlendMode();
end;



end.

