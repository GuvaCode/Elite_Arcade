unit ModelManager;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, r3d,
  Raylib, Enhanced, Generics.Collections, SyncObjs;

type
  TModelHandle = Integer;

  // Информация о модели с поддержкой дополнительной (упрощенной) модели
  TModelInfo = record
    Model: TR3D_Model;           // Основная модель (r3d)
    EnhancedModel: TModel;       // Низкополигональная модель для коллайдера (raylib)
    EnhancedCollider: TEnhancedCollider; // Улучшенный коллайдер для mesh коллизий
    HasEnhancedCollider: Boolean; // Флаг наличия коллайдера
    FileName: string;            // Путь к основной модели или ключ для памяти
    EnhancedFileName: string;    // Путь к упрощенной модели
    RefCount: Integer;           // Счетчик ссылок
    Loaded: Boolean;             // Флаг загрузки основной модели
    EnhancedLoaded: Boolean;     // Флаг загрузки упрощенной модели
    IsMemoryModel: Boolean;      // Флаг, что модель загружена из памяти
  end;

  // Ссылка на модель (безопасный дескриптор)
  TModelRef = record
    Handle: TModelHandle;        // Только дескриптор, без указателя
  end;

  { TModelManager - Безопасный менеджер моделей с поддержкой упрощенных моделей для коллайдеров }
  TModelManager = class
  private
    FModels: specialize TDictionary<TModelHandle, TModelInfo>;  // Словарь всех моделей
    FNextHandle: TModelHandle;                                   // Следующий доступный дескриптор
    FCriticalSection: TCriticalSection;                          // Для потокобезопасности

    function GetNewHandle: TModelHandle;                         // Получить новый дескриптор
    function InternalLoadModel(const FilePath: string;
      Flags: R3D_ImportFlags): TModelHandle;                     // Внутренняя загрузка модели (r3d) из файла
    function InternalLoadModelFromMemory(const Data: Pointer; Size: Cardinal;
      const Hint: string; Flags: R3D_ImportFlags): TModelHandle; // Внутренняя загрузка модели из памяти
    function InternalLoadEnhancedModel(const Handle: TModelHandle;
      const FilePath: string): Boolean;                          // Загрузка упрощенной модели (raylib)
    function InternalBuildEnhancedCollider(const Handle: TModelHandle;
      const MeshModelPath: string = ''): Boolean;                // Построение улучшенного коллайдера

    // Вспомогательная функция для генерации ключа кэша из данных
    function GenerateMemoryKey(const Data: Pointer; Size: Cardinal; const Hint: string): string;
  public
    constructor Create;
    destructor Destroy; override;

    // Приобрести модель из файла без упрощенной версии (с кэшированием)
    function AcquireModel(const FilePath: string;
      Flags: R3D_ImportFlags = 0): TModelRef;

    // Приобрести модель из файла с опциональной упрощенной версией для коллайдера (с кэшированием)
    function AcquireModelWithEnhanced(const FilePath: string;
      const EnhancedFilePath: string = '';
      Flags: R3D_ImportFlags = 0): TModelRef;

    // Приобрести модель из памяти без упрощенной версии (с кэшированием)
    function AcquireModelFromMemory(const Data: Pointer; Size: Cardinal;
      const Hint: string; Flags: R3D_ImportFlags = 0): TModelRef;

    // Приобрести модель из памяти с опциональной упрощенной версией (с кэшированием)
    function AcquireModelFromMemoryWithEnhanced(const Data: Pointer; Size: Cardinal;
      const Hint: string; const EnhancedFilePath: string = '';
      Flags: R3D_ImportFlags = 0): TModelRef;

    // Загрузить новую независимую копию модели из файла (без кэширования)
    function LoadModelCopy(const FilePath: string; Flags: R3D_ImportFlags = 0): TModelRef;

    // Загрузить новую независимую копию модели из памяти (без кэширования)
    function LoadModelCopyFromMemory(const Data: Pointer; Size: Cardinal;
      const Hint: string; Flags: R3D_ImportFlags = 0): TModelRef;

    // Загрузить новую независимую копию модели из файла с упрощенной версией
    function LoadModelCopyWithEnhanced(const FilePath: string;
      const EnhancedFilePath: string = ''; Flags: R3D_ImportFlags = 0): TModelRef;

    // Освободить модель (уменьшить счетчик ссылок)
    procedure ReleaseModel(var ModelRef: TModelRef);

    // Получить указатель на основную модель (r3d)
    function GetModel(const ModelRef: TModelRef): PR3D_Model;

    // Получить указатель на упрощенную модель (raylib) (может вернуть nil, если не загружена)
    function GetEnhancedModel(const ModelRef: TModelRef): PModel;

    // Получить указатель на улучшенный коллайдер
    function GetEnhancedCollider(const ModelRef: TModelRef): PEnhancedCollider;

    // Проверить наличие улучшенного коллайдера
    function HasEnhancedCollider(const ModelRef: TModelRef): Boolean;

    // Проверить валидность модели
    function IsModelValid(const ModelRef: TModelRef): Boolean;

    // Проверить наличие упрощенной модели
    function HasEnhancedModel(const ModelRef: TModelRef): Boolean;

    // Очистить неиспользуемые модели
    procedure CleanupUnusedModels;

    // Вывести статистику использования
    procedure PrintStats;
  end;

// Вспомогательная функция для простого хеширования данных
function SimpleHash(const Data: Pointer; Size: Cardinal): Cardinal;

implementation

// Простая хеш-функция для генерации ключа из данных
function SimpleHash(const Data: Pointer; Size: Cardinal): Cardinal;
var
  i: Cardinal;
  Bytes: PByte;
begin
  Result := 0;
  Bytes := PByte(Data);
  for i := 0 to Size - 1 do
  begin
    Result := ((Result shl 5) - Result) + Bytes[i];
  end;
end;

constructor TModelManager.Create;
begin
  inherited Create;
  FModels := specialize TDictionary<TModelHandle, TModelInfo>.Create;
  FNextHandle := 1;
  FCriticalSection := TCriticalSection.Create;
end;

destructor TModelManager.Destroy;
var
  Pair: specialize TPair<TModelHandle, TModelInfo>;
  ToRemove: specialize TList<TModelHandle>;
  Handle: TModelHandle;
  Info: TModelInfo;
begin
  // Сначала собираем все ключи, которые нужно удалить
  ToRemove := specialize TList<TModelHandle>.Create;
  try
    FCriticalSection.Enter;
    try
      for Pair in FModels do
      begin
        ToRemove.Add(Pair.Key);
      end;

      // Теперь удаляем, собирая информацию из словаря
      for Handle in ToRemove do
      begin
        if FModels.TryGetValue(Handle, Info) then
        begin
          if Info.Loaded then
            R3D_UnloadModel(Info.Model, True);
          if Info.EnhancedLoaded then
            UnloadModel(Info.EnhancedModel);
          if Info.HasEnhancedCollider then
            FreeEnhancedCollider(Info.EnhancedCollider);
        end;
      end;

      FModels.Clear;
    finally
      FCriticalSection.Leave;
    end;
  finally
    ToRemove.Free;
    FCriticalSection.Free;
  end;

  FModels.Free;
  inherited Destroy;
end;

function TModelManager.GetNewHandle: TModelHandle;
begin
  Result := FNextHandle;
  Inc(FNextHandle);
end;

function TModelManager.InternalLoadModel(const FilePath: string;
  Flags: R3D_ImportFlags): TModelHandle;
var
  Info: TModelInfo;
begin
  Result := GetNewHandle;
  FillChar(Info, SizeOf(TModelInfo), 0);

  // Загружаем основную модель (r3d) из файла
  Info.Model := R3D_LoadModelEx(PAnsiChar(FilePath), Flags);
  Info.Loaded := Info.Model.meshCount > 0;
  Info.FileName := FilePath;
  Info.RefCount := 0;
  Info.EnhancedLoaded := False;
  Info.IsMemoryModel := False;
  Info.HasEnhancedCollider := False;

  // Инициализируем пустые структуры
  FillChar(Info.EnhancedModel, SizeOf(TModel), 0);
  FillChar(Info.EnhancedCollider, SizeOf(TEnhancedCollider), 0);

  if Info.Loaded then
    FModels.Add(Result, Info)
  else
    Result := -1;  // Ошибка загрузки
end;

function TModelManager.InternalLoadModelFromMemory(const Data: Pointer;
  Size: Cardinal; const Hint: string; Flags: R3D_ImportFlags): TModelHandle;
var
  Info: TModelInfo;
begin
  Result := GetNewHandle;
  FillChar(Info, SizeOf(TModelInfo), 0);

  // Загружаем основную модель из памяти (r3d)
  if Hint <> '' then
    Info.Model := R3D_LoadModelFromMemoryEx(Data, Size, PAnsiChar(Hint), Flags)
  else
    Info.Model := R3D_LoadModelFromMemory(Data, Size, nil);

  Info.Loaded := Info.Model.meshCount > 0;
  Info.FileName := GenerateMemoryKey(Data, Size, Hint);
  Info.RefCount := 0;
  Info.EnhancedLoaded := False;
  Info.IsMemoryModel := True;
  Info.HasEnhancedCollider := False;

  // Инициализируем пустые структуры
  FillChar(Info.EnhancedModel, SizeOf(TModel), 0);
  FillChar(Info.EnhancedCollider, SizeOf(TEnhancedCollider), 0);

  if Info.Loaded then
    FModels.Add(Result, Info)
  else
    Result := -1;  // Ошибка загрузки
end;

function TModelManager.InternalLoadEnhancedModel(const Handle: TModelHandle;
  const FilePath: string): Boolean;
var
  Info: TModelInfo;
begin
  Result := False;

  if not FModels.TryGetValue(Handle, Info) then
    Exit;

  // Загружаем упрощенную модель (raylib) только если она еще не загружена и путь указан
  if not Info.EnhancedLoaded and (FilePath <> '') then
  begin
    Info.EnhancedModel := LoadModel(PAnsiChar(FilePath));
    Info.EnhancedLoaded := Info.EnhancedModel.meshCount > 0;
    Info.EnhancedFileName := FilePath;

    if Info.EnhancedLoaded then
    begin
      FModels[Handle] := Info;
      Result := True;
    end;
  end
  else
    Result := Info.EnhancedLoaded;
end;

function TModelManager.InternalBuildEnhancedCollider(const Handle: TModelHandle;
  const MeshModelPath: string = ''): Boolean;
var
  Info: TModelInfo;
  ModelToUse: TModel;
begin
  Result := False;

  if not FModels.TryGetValue(Handle, Info) then
    Exit;

  // Если коллайдер уже есть - возвращаем true
  if Info.HasEnhancedCollider then
    Exit(True);

  // Пытаемся использовать упрощенную модель, если она загружена
  if Info.EnhancedLoaded and (Info.EnhancedModel.meshCount > 0) then
  begin
    ModelToUse := Info.EnhancedModel;
  end
  // Иначе пробуем загрузить модель из файла
  else if MeshModelPath <> '' then
  begin
    ModelToUse := LoadModel(PAnsiChar(MeshModelPath));
    if ModelToUse.meshCount = 0 then
    begin
      UnloadModel(ModelToUse);
      Exit;
    end;
  end
  // Иначе используем основную модель (если она не для рендеринга)
  else if Info.Loaded then
  begin
    // Создаём временную TModel из TR3D_Model
    // Это сложно, поэтому лучше всегда предоставлять упрощенную модель
    // Writeln('WARNING: Building collider from main model - may be slow!');
    ModelToUse := Default(TModel);
    // TODO: Конвертация TR3D_Model -> TModel
  end
  else
    Exit;

  // Создаем улучшенный коллайдер
  Info.EnhancedCollider := CreateEnhancedColliderFromModel(ModelToUse);
  Info.HasEnhancedCollider := Info.EnhancedCollider.isValid;

  // Если загружали временную модель - выгружаем
  if (MeshModelPath <> '') and not Info.EnhancedLoaded then
    UnloadModel(ModelToUse);

  if Info.HasEnhancedCollider then
  begin
    FModels[Handle] := Info;
    Result := True;
  end;
end;

function TModelManager.GenerateMemoryKey(const Data: Pointer; Size: Cardinal;
  const Hint: string): string;
begin
  Result := Format('mem_%s_%.8x', [Hint, SimpleHash(Data, Size)]);
end;

function TModelManager.AcquireModel(const FilePath: string;
  Flags: R3D_ImportFlags): TModelRef;
begin
  Result := AcquireModelWithEnhanced(FilePath, '', Flags);
end;

function TModelManager.AcquireModelWithEnhanced(const FilePath: string;
  const EnhancedFilePath: string; Flags: R3D_ImportFlags): TModelRef;
var
  Handle: TModelHandle;
  Info: TModelInfo;
  Pair: specialize TPair<TModelHandle, TModelInfo>;
  Found: Boolean;
begin
  Result.Handle := -1;

  FCriticalSection.Enter;
  try
    Found := False;

    // Поиск существующей модели
    for Pair in FModels do
    begin
      Info := Pair.Value;
      if Info.Loaded and not Info.IsMemoryModel and (Info.FileName = FilePath) then
      begin
        if (EnhancedFilePath = '') and (Info.EnhancedFileName = '') then
        begin
          Handle := Pair.Key;
          Found := True;
          Break;
        end
        else if (EnhancedFilePath <> '') and (Info.EnhancedFileName = EnhancedFilePath) then
        begin
          Handle := Pair.Key;
          Found := True;
          Break;
        end;
      end;
    end;

    // Если модель не найдена, загружаем новую
    if not Found then
    begin
      Handle := InternalLoadModel(FilePath, Flags);
      if Handle < 0 then
        Exit;

      Info := FModels[Handle];

      if EnhancedFilePath <> '' then
      begin
        InternalLoadEnhancedModel(Handle, EnhancedFilePath);
      end;

      // Автоматически строим улучшенный коллайдер
      if Info.EnhancedLoaded then
        InternalBuildEnhancedCollider(Handle, '')
      else if EnhancedFilePath <> '' then
        InternalBuildEnhancedCollider(Handle, EnhancedFilePath);
    end;

    // Увеличиваем счетчик ссылок
    Info := FModels[Handle];
    Inc(Info.RefCount);
    FModels[Handle] := Info;
    Result.Handle := Handle;

  finally
    FCriticalSection.Leave;
  end;
end;

function TModelManager.AcquireModelFromMemory(const Data: Pointer;
  Size: Cardinal; const Hint: string; Flags: R3D_ImportFlags): TModelRef;
begin
  Result := AcquireModelFromMemoryWithEnhanced(Data, Size, Hint, '', Flags);
end;

function TModelManager.AcquireModelFromMemoryWithEnhanced(const Data: Pointer;
  Size: Cardinal; const Hint: string; const EnhancedFilePath: string;
  Flags: R3D_ImportFlags): TModelRef;
var
  Handle: TModelHandle;
  Info: TModelInfo;
  Pair: specialize TPair<TModelHandle, TModelInfo>;
  Found: Boolean;
  MemoryKey: string;
begin
  Result.Handle := -1;

  if Data = nil then
    Exit;

  FCriticalSection.Enter;
  try
    Found := False;
    MemoryKey := GenerateMemoryKey(Data, Size, Hint);

    for Pair in FModels do
    begin
      Info := Pair.Value;
      if Info.Loaded and Info.IsMemoryModel and (Info.FileName = MemoryKey) then
      begin
        if (EnhancedFilePath = '') and (Info.EnhancedFileName = '') then
        begin
          Handle := Pair.Key;
          Found := True;
          Break;
        end
        else if (EnhancedFilePath <> '') and (Info.EnhancedFileName = EnhancedFilePath) then
        begin
          Handle := Pair.Key;
          Found := True;
          Break;
        end;
      end;
    end;

    if not Found then
    begin
      Handle := InternalLoadModelFromMemory(Data, Size, Hint, Flags);
      if Handle < 0 then
        Exit;

      Info := FModels[Handle];
      Info.FileName := MemoryKey;
      FModels[Handle] := Info;

      if EnhancedFilePath <> '' then
      begin
        InternalLoadEnhancedModel(Handle, EnhancedFilePath);
      end;

      // Автоматически строим улучшенный коллайдер
      if Info.EnhancedLoaded then
        InternalBuildEnhancedCollider(Handle, '')
      else if EnhancedFilePath <> '' then
        InternalBuildEnhancedCollider(Handle, EnhancedFilePath);
    end;

    Info := FModels[Handle];
    Inc(Info.RefCount);
    FModels[Handle] := Info;
    Result.Handle := Handle;

  finally
    FCriticalSection.Leave;
  end;
end;

// Загрузить новую независимую копию модели из файла (без кэширования)
function TModelManager.LoadModelCopy(const FilePath: string;
  Flags: R3D_ImportFlags): TModelRef;
var
  Handle: TModelHandle;
  Info: TModelInfo;
begin
  Result.Handle := -1;

  FCriticalSection.Enter;
  try
    Handle := InternalLoadModel(FilePath, Flags);
    if Handle < 0 then Exit;

    Info := FModels[Handle];
    Info.RefCount := 1;
    FModels[Handle] := Info;

    Result.Handle := Handle;
  finally
    FCriticalSection.Leave;
  end;
end;

// Загрузить новую независимую копию модели из памяти (без кэширования)
function TModelManager.LoadModelCopyFromMemory(const Data: Pointer;
  Size: Cardinal; const Hint: string; Flags: R3D_ImportFlags): TModelRef;
var
  Handle: TModelHandle;
  Info: TModelInfo;
begin
  Result.Handle := -1;

  if Data = nil then Exit;

  FCriticalSection.Enter;
  try
    Handle := InternalLoadModelFromMemory(Data, Size, Hint, Flags);
    if Handle < 0 then Exit;

    Info := FModels[Handle];
    Info.RefCount := 1;
    FModels[Handle] := Info;

    Result.Handle := Handle;
  finally
    FCriticalSection.Leave;
  end;
end;

// Загрузить новую независимую копию модели из файла с упрощенной версией
function TModelManager.LoadModelCopyWithEnhanced(const FilePath: string;
  const EnhancedFilePath: string; Flags: R3D_ImportFlags): TModelRef;
var
  Handle: TModelHandle;
  Info: TModelInfo;
begin
  Result.Handle := -1;

  FCriticalSection.Enter;
  try
    Handle := InternalLoadModel(FilePath, Flags);
    if Handle < 0 then Exit;

    Info := FModels[Handle];

    if EnhancedFilePath <> '' then
    begin
      InternalLoadEnhancedModel(Handle, EnhancedFilePath);
      Info := FModels[Handle];
    end;

    // Строим улучшенный коллайдер
    if Info.EnhancedLoaded then
      InternalBuildEnhancedCollider(Handle, '')
    else if EnhancedFilePath <> '' then
      InternalBuildEnhancedCollider(Handle, EnhancedFilePath);

    Info.RefCount := 1;
    FModels[Handle] := Info;

    Result.Handle := Handle;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TModelManager.ReleaseModel(var ModelRef: TModelRef);
var
  Info: TModelInfo;
begin
  if ModelRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FModels.TryGetValue(ModelRef.Handle, Info) then
    begin
      Dec(Info.RefCount);

      // Если модель больше не используется, выгружаем её
      if Info.RefCount <= 0 then
      begin
        if Info.Loaded then
        begin
          R3D_UnloadModel(Info.Model, True);
          Info.Loaded := False;
        end;

        if Info.EnhancedLoaded then
        begin
          UnloadModel(Info.EnhancedModel);
          Info.EnhancedLoaded := False;
        end;

        if Info.HasEnhancedCollider then
        begin
          FreeEnhancedCollider(Info.EnhancedCollider);
          Info.HasEnhancedCollider := False;
        end;

        // Удаляем модель из словаря
        FModels.Remove(ModelRef.Handle);
      end
      else
      begin
        FModels[ModelRef.Handle] := Info;
      end;
    end;

    ModelRef.Handle := -1;
  finally
    FCriticalSection.Leave;
  end;
end;

function TModelManager.GetModel(const ModelRef: TModelRef): PR3D_Model;
var
  Info: TModelInfo;
begin
  Result := nil;

  if ModelRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FModels.TryGetValue(ModelRef.Handle, Info) and Info.Loaded then
      Result := @Info.Model;
  finally
    FCriticalSection.Leave;
  end;
end;

function TModelManager.GetEnhancedModel(const ModelRef: TModelRef): PModel;
var
  Info: TModelInfo;
begin
  Result := nil;

  if ModelRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FModels.TryGetValue(ModelRef.Handle, Info) and Info.EnhancedLoaded then
      Result := @Info.EnhancedModel;
  finally
    FCriticalSection.Leave;
  end;
end;

function TModelManager.GetEnhancedCollider(const ModelRef: TModelRef): PEnhancedCollider;
var
  Info: TModelInfo;
begin
  Result := nil;

  if ModelRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FModels.TryGetValue(ModelRef.Handle, Info) and Info.HasEnhancedCollider then
      Result := @Info.EnhancedCollider;
  finally
    FCriticalSection.Leave;
  end;
end;

function TModelManager.HasEnhancedCollider(const ModelRef: TModelRef): Boolean;
var
  Info: TModelInfo;
begin
  Result := False;

  if ModelRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    Result := FModels.TryGetValue(ModelRef.Handle, Info) and Info.HasEnhancedCollider;
  finally
    FCriticalSection.Leave;
  end;
end;

function TModelManager.IsModelValid(const ModelRef: TModelRef): Boolean;
var
  Info: TModelInfo;
begin
  Result := False;

  if ModelRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    Result := FModels.TryGetValue(ModelRef.Handle, Info) and Info.Loaded;
  finally
    FCriticalSection.Leave;
  end;
end;

function TModelManager.HasEnhancedModel(const ModelRef: TModelRef): Boolean;
var
  Info: TModelInfo;
begin
  Result := False;

  if ModelRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    Result := FModels.TryGetValue(ModelRef.Handle, Info) and Info.EnhancedLoaded;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TModelManager.CleanupUnusedModels;
var
  Handle: TModelHandle;
  Info: TModelInfo;
  Pair: specialize TPair<TModelHandle, TModelInfo>;
  ToRemove: specialize TList<TModelHandle>;
begin
  ToRemove := specialize TList<TModelHandle>.Create;
  try
    FCriticalSection.Enter;
    try
      for Pair in FModels do
      begin
        Handle := Pair.Key;
        Info := Pair.Value;

        if (Info.RefCount <= 0) and Info.Loaded then
        begin
          if Info.Loaded then
          begin
            R3D_UnloadModel(Info.Model, True);
            Info.Loaded := False;
          end;

          if Info.EnhancedLoaded then
          begin
            UnloadModel(Info.EnhancedModel);
            Info.EnhancedLoaded := False;
          end;

          if Info.HasEnhancedCollider then
          begin
            FreeEnhancedCollider(Info.EnhancedCollider);
            Info.HasEnhancedCollider := False;
          end;

          FModels[Handle] := Info;
          ToRemove.Add(Handle);
        end;
      end;

      for Handle in ToRemove do
        FModels.Remove(Handle);

    finally
      FCriticalSection.Leave;
    end;
  finally
    ToRemove.Free;
  end;
end;

procedure TModelManager.PrintStats;
var
  Info: TModelInfo;
  Pair: specialize TPair<TModelHandle, TModelInfo>;
  LoadedCount, EnhancedCount, ColliderCount, TotalRefs, MemoryModelsCount: Integer;
begin
  LoadedCount := 0;
  EnhancedCount := 0;
  ColliderCount := 0;
  TotalRefs := 0;
  MemoryModelsCount := 0;

  FCriticalSection.Enter;
  try
    for Pair in FModels do
    begin
      Info := Pair.Value;
      if Info.Loaded then
        Inc(LoadedCount);
      if Info.EnhancedLoaded then
        Inc(EnhancedCount);
      if Info.HasEnhancedCollider then
        Inc(ColliderCount);
      Inc(TotalRefs, Info.RefCount);
      if Info.IsMemoryModel then
        Inc(MemoryModelsCount);
    end;
  finally
    FCriticalSection.Leave;
  end;

  // Writeln(Format('=== Model Manager Statistics ===', []));
  // Writeln(Format('Total models: %d', [FModels.Count]));
  // Writeln(Format('Loaded main models (r3d): %d', [LoadedCount]));
  // Writeln(Format('  - from files: %d', [LoadedCount - MemoryModelsCount]));
  // Writeln(Format('  - from memory: %d', [MemoryModelsCount]));
  // Writeln(Format('Loaded enhanced models (raylib): %d', [EnhancedCount]));
  // Writeln(Format('Built enhanced colliders: %d', [ColliderCount]));
  // Writeln(Format('Total active references: %d', [TotalRefs]));
end;

end.
