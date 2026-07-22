unit EliteUniverse;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, uequipment;

const


  // Константы вселенной
  GALAXY_SIZE = 256;           // Количество планет в галактике
  ALIEN_ITEMS = 16;            // Индекс для инопланетных товаров
  LAST_TRADE = ALIEN_ITEMS;    // Последний индекс торгового товара
  MAX_FUEL = 70;               // Максимальный запас топлива (7.0 LY)
  FUEL_COST = 2;               // Стоимость топлива за 0.1 LY (0.2 CR)

  // Специальные планеты в первой галактике
  NUMBER_LAVE = 7;             // Индекс планеты Lave
  NUMBER_ZAONCE = 129;         // Индекс планеты Zaonce
  NUMBER_DISO = 147;           // Индекс планеты Diso
  NUMBER_RIED = 46;            // Индекс планеты Ried

type
  // Типы станций
  TStationType = (stCoriolis, stDodecahedron, stIcosahedron);
    TPlanetType = (ptDesert, ptTropical, ptSubtropical, ptIce, ptForest, ptVolcanic,
                ptOcean, ptLava);

  // Четырёхбайтовый генератор случайных чисел для описания планет
  TFastSeed = record
    A, B, C, D: Byte;
  end;

  // Шестибайтовое начальное число для генерации галактики
  TGalaxySeed = record
    W0, W1, W2: Word;
  end;

  // Структура данных планеты
  TPlanet = record
    X, Y: Integer;           // Координаты планеты (0-255)
    Economy: Integer;        // Тип экономики (0-7)
    Government: Integer;     // Тип правительства (0-7)
    TechLevel: Integer;      // Уровень технологий (0-16)
    Population: Integer;     // Население (в миллиардах * 8)
    Productivity: Integer;   // Экономическая производительность
    Radius: Integer;         // Радиус планеты
    Seed: TFastSeed;         // Начальное число для генерации описания
    Name: string[12];        // Название планеты
    Temperature: Single;     // Температура планеты (нормализованная 0-1)
    SeaLevel: Single;        // Уровень моря (-1..1, где отрицательное - суше, положительное - больше воды)
    StationType: TStationType; // Тип станции (opositive economy)
  end;

  // Определение торгового товара
  TTradeGood = record
    BasePrice: Integer;      // Базовая цена
    Gradient: Integer;       // Градиент изменения цены
    BaseQuantity: Integer;   // Базовое количество
    MaskByte: Integer;       // Маска для флуктуаций
    Units: Integer;          // Единицы измерения (0=тонны, 1=кг, 2=г)
    Name: string[50];        // Название товара
  end;

  // Рыночные данные для планеты
  TMarket = record
    Quantity: array[0..LAST_TRADE] of Integer;  // Доступное количество
    Price: array[0..LAST_TRADE] of Integer;     // Цена (в 0.1 CR)
  end;

  // Состояние игрока
  TTradePlayer = record
    Cash: Integer;           // Деньги (в 0.1 CR, 100 = 10.0 CR)
    Fuel: Integer;           // Топливо (в 0.1 LY, 70 = 7.0 LY)
    Cargo: array[0..LAST_TRADE] of Integer;  // Грузовой отсек
    CargoCapacity: Integer;  // Вместимость грузового отсека (в тоннах)
    CurrentPlanet: Integer;  // Текущая планета (индекс 0-255)
    GalaxyNumber: Integer;   // Номер галактики (1-8)
    ShipIndex: Integer;      // Индекс текущего корабля в ShipDefs
    InstalledEquipment: array[0..MAX_EQUIPMENT - 1] of TEquipmentType;
    EquipmentCount: Integer;
    ForwardWeapon: TLaserType;
    AftWeapon: TLaserType;
    PortWeapon: TLaserType;
    StarboardWeapon: TLaserType;
    MissileCount: Integer;
    HardenedMissiles: Integer;
    PassengerBerths: Integer;
    Passengers: array[0..3] of TPassengerContract;
    PassengerCount: Integer;
    KillCount: Integer;
    Rating: TShipRating;
    FuelScoops: Boolean;
    FuelInjectors: Boolean;
    ECM: Boolean;
    EscapePod: Boolean;
    DockingComputer: Boolean;
    CloakingDevice: Boolean;
    EnergyRechargeMultiplier: Single;
  end;

  { TEliteUniverse - Главный класс для генерации и управления вселенной Elite }
  TEliteUniverse = class
  private
    FGalaxy: array[0..GALAXY_SIZE - 1] of TPlanet;  // Массив планет
    FCurrentGalaxy: Integer;      // Текущая галактика
    FSeed: TGalaxySeed;           // Начальное число для генерации
    FNativeRand: Boolean;         // Использовать нативный генератор
    FLastRand: Cardinal;          // Последнее случайное число
    FCommodities: array[0..LAST_TRADE] of TTradeGood;  // Торговые товары
    FPlayer: TTradePlayer;             // Состояние игрока
    FCurrentMarket: TMarket;      // Текущий рынок

    FDescriptions: array[1..8, 0..GALAXY_SIZE - 1] of string;  // Массив описаний для всех галактик
    FDescriptionFile: string;                            // Имя файла с описаниями

    // Генерация случайных чисел
    procedure InitRand(Seed: Cardinal);           // Инициализация ГСЧ
    function RandomWord: Integer;                 // Случайное слово (0-65535)
    function RandomByte: Byte;                    // Случайный байт (0-255)
    procedure TwistSeed(var S: TGalaxySeed);      // Перемешивание начального числа

    // Генерация галактики
    function RotateLeft(X: Word): Word;           // Циклический сдвиг влево
    function Twist(X: Word): Word;                // Преобразование слова
    procedure AdvanceGalaxy;                      // Переход к следующей галактике (внутренний)
    function GeneratePlanet(var S: TGalaxySeed; PlanetIndex: Integer): TPlanet;  // Создание планеты

    // Генерация рынка
    function GenerateMarket(Fluctuation: Byte; const Planet: TPlanet): TMarket;

    // Описание планеты
    function GenerateDescription(const Planet: TPlanet): string;

  public
    constructor Create;
    destructor Destroy; override;

    // Управление галактикой
   procedure BuildGalaxy(GalaxyNum: Integer; LoadDescriptions: Boolean = True);    // Генерация указанной галактики
    procedure NextGalaxy;                          // Переход к следующей галактике (публичный)

    // Информация о планетах
    function GetPlanet(Index: Integer): TPlanet;           // Получить данные планеты
    function FindPlanetByName(const Name: string): Integer; // Найти планету по имени
    function GetPlanetName(Index: Integer): string;        // Получить название планеты
    function GetPlanetEconomy(Index: Integer): string;     // Получить название экономики
    function GetPlanetGovernment(Index: Integer): string;  // Получить название правительства
    function GetPlanetDescription(Index: Integer): string; // Получить описание планеты
    procedure SetDescriptionFile(const Filename: string); // Установить файл описаний
    procedure LoadDescriptionsFromFile(const Filename: string);
    // Расстояние и навигация
    function DistanceBetween(Index1, Index2: Integer): Integer;  // Расстояние в 0.1 LY
    function CanJump(FromIdx, ToIdx: Integer): Boolean;          // Можно ли прыгнуть
    function GetJumpFuelCost(FromIdx, ToIdx: Integer): Integer;  // Стоимость прыжка в топливе

    // Рыночные функции
    procedure UpdateMarket;                          // Обновить текущий рынок
    function GetPrice(GoodIndex: Integer): Integer;  // Получить цену товара
    function GetQuantity(GoodIndex: Integer): Integer; // Получить количество товара
    function CanBuy(GoodIndex, Amount: Integer): Boolean;   // Можно ли купить
    function CanSell(GoodIndex, Amount: Integer): Boolean;  // Можно ли продать
    function BuyGoods(GoodIndex, Amount: Integer): Integer;   // Купить товар
    function SellGoods(GoodIndex, Amount: Integer): Integer;  // Продать товар

    // Топливо
    function CanBuyFuel(Amount: Integer): Boolean;     // Можно ли купить топливо
    function BuyFuel(Amount: Integer): Integer;        // Купить топливо

    // Прыжок
    function JumpToPlanet(Index: Integer): Boolean;    // Прыжок к планете

    // Состояние игрока
    procedure SetCash(Cash: Integer);                  // Установить деньги
    procedure AddCash(Amount: Integer);                // Добавить деньги
    function GetCash: Integer;                         // Получить деньги
    function GetCashFloat: Single;                     // Получить деньги как число с плавающей точкой
    function GetFuel: Single;                          // Получить топливо в LY
    procedure SetFuel(Fuel: Single);                   // Установить топливо
    function GetFreeCargoSpace: Integer;               // Получить свободное место в трюме
    function GetCargoTotal: Integer;                   // Получить общий вес груза
    function GetCargoAmount(GoodIndex: Integer): Integer; // Получить количество конкретного груза

    // Информация о товарах
    function GetTradeGoodName(Index: Integer): string; // Название товара
    function GetTradeGoodUnit(Index: Integer): string; // Единица измерения
    function GetTradeGoodCount: Integer;               // Количество товаров

    // Информация о галактике
    function GetGalaxyNumber: Integer;                 // Номер галактики
    function GetCurrentPlanetIndex: Integer;           // Индекс текущей планеты
    procedure SetCurrentPlanet(Index: Integer);        // Установить текущую планету

    function GetCurrentPlanet: TPlanet;                // Данные текущей планеты

    // Список планет в радиусе
    procedure GetPlanetsInRange(Range: Integer; var Indices: array of Integer;
                                var Count: Integer);   // Планеты в радиусе

    // Оборудование
    function BuyEquipment(EqID: TEquipmentType): Boolean;
    function SellEquipment(EqID: TEquipmentType): Boolean;
    function HasEquipment(EqID: TEquipmentType): Boolean;
    function CanBuyEquipment(EqID: TEquipmentType): Boolean;
    procedure InstallEquipment(EqID: TEquipmentType);
    procedure RemoveEquipment(EqID: TEquipmentType);
    function GetEquipmentCount: Integer;
    function GetEquipment(Index: Integer): TEquipmentType;

    // Корабль
    function BuyShip(ShipIndex: Integer): Boolean;
    function CanBuyShip(ShipIndex: Integer): Boolean;
    function GetShipTradeInValue: Integer;
    function GetPlayerShipDef: TShipDefinition;

    // Пассажиры
    function AddPassenger(const AName, ASpecies: string; ADestPlanet: Integer;
      AFee, AAdvance, ARisk: Integer; ADeadline: Double): Boolean;
    function RemovePassenger(Index: Integer): Boolean;
    function GetPassengerCount: Integer;
    function GetPassenger(Index: Integer): TPassengerContract;
    procedure CheckPassengerContracts(CurrentTime: Double);
    function GeneratePassengerContracts(StationTechLevel: Integer; CurrentTime: Double): Integer;

    // Рейтинг
    function AddKill: Integer;
    function GetKillCount: Integer;
    function GetRating: TShipRating;
    function GetRatingName: string;

    // Ракеты
    function UseMissile: Boolean;

    // Свойства
    property Player: TTradePlayer read FPlayer;
    property CurrentMarket: TMarket read FCurrentMarket;

    // Тип станции
    function GetStationType(PlanetIndex: Integer): TStationType;
    function GetStationTypeName(PlanetIndex: Integer): string;

    // Типы планет
    function GetPlanetType(PlanetIndex: Integer): TPlanetType;
    function GetPlanetTypeName(PlanetIndex: Integer): string;

    // Климатические параметры
    function GetPlanetTemperature(PlanetIndex: Integer): Single;
    function GetPlanetSeaLevel(PlanetIndex: Integer): Single;
    function GetPlanetTypeByParams(const Planet: TPlanet): TPlanetType;

  end;

implementation

// Базовые числа для генерации галактики 1
const
  BASE0 = $5A4A;
  BASE1 = $0248;
  BASE2 = $B753;

  // Пары для генерации названий планет (64 символа как в оригинале)
  Pairs: array[0..63] of AnsiChar =
    '..LEXEGEZACEBISOUSESARMAINDIREA.ERATENBERALAVETIEDORQUANTEISRION';

  // Пары для случайных названий в описании (89 символов)
  Pairs0: array[0..88] of Char =
    'ABOUSEITILETSTONLONUTHNO...LEXEGEZACEBISOUSESARMAINDIREA.ERATENBERALAVETIEDORQUANTEISRION';

  // Названия правительств
  GovernmentNames: array[0..7] of string = (
    'Anarchy', 'Feudal', 'Multi-gov', 'Dictatorship',
    'Communist', 'Confederacy', 'Democracy', 'Corporate State'
  );

  // Названия экономик
  EconomyNames: array[0..7] of string = (
    'Rich Industrial', 'Average Industrial', 'Poor Industrial', 'Mainly Industrial',
    'Mainly Agricultural', 'Rich Agricultural', 'Average Agricultural', 'Poor Agricultural'
  );

  // Названия единиц измерения
  UnitNames: array[0..2] of string = ('t', 'kg', 'g');

  // Данные торговых товаров
  TradeGoodsData: array[0..16] of TTradeGood = (
    (BasePrice:$13; Gradient:-$02; BaseQuantity:$06; MaskByte:$01; Units:0; Name:'Food'),
    (BasePrice:$14; Gradient:-$01; BaseQuantity:$0A; MaskByte:$03; Units:0; Name:'Textiles'),
    (BasePrice:$41; Gradient:-$03; BaseQuantity:$02; MaskByte:$07; Units:0; Name:'Radioactives'),
    (BasePrice:$28; Gradient:-$05; BaseQuantity:$E2; MaskByte:$1F; Units:0; Name:'Slaves'),
    (BasePrice:$53; Gradient:-$05; BaseQuantity:$FB; MaskByte:$0F; Units:0; Name:'Liquor/Wines'),
    (BasePrice:$C4; Gradient:+$08; BaseQuantity:$36; MaskByte:$03; Units:0; Name:'Luxuries'),
    (BasePrice:$EB; Gradient:+$1D; BaseQuantity:$08; MaskByte:$78; Units:0; Name:'Narcotics'),
    (BasePrice:$9A; Gradient:+$0E; BaseQuantity:$38; MaskByte:$03; Units:0; Name:'Computers'),
    (BasePrice:$75; Gradient:+$06; BaseQuantity:$28; MaskByte:$07; Units:0; Name:'Machinery'),
    (BasePrice:$4E; Gradient:+$01; BaseQuantity:$11; MaskByte:$1F; Units:0; Name:'Alloys'),
    (BasePrice:$7C; Gradient:+$0D; BaseQuantity:$1D; MaskByte:$07; Units:0; Name:'Firearms'),
    (BasePrice:$B0; Gradient:-$09; BaseQuantity:$DC; MaskByte:$3F; Units:0; Name:'Furs'),
    (BasePrice:$20; Gradient:-$01; BaseQuantity:$35; MaskByte:$03; Units:0; Name:'Minerals'),
    (BasePrice:$61; Gradient:-$01; BaseQuantity:$42; MaskByte:$07; Units:1; Name:'Gold'),
    (BasePrice:$AB; Gradient:-$02; BaseQuantity:$37; MaskByte:$1F; Units:1; Name:'Platinum'),
    (BasePrice:$2D; Gradient:-$01; BaseQuantity:$FA; MaskByte:$0F; Units:2; Name:'Gem-Stones'),
    (BasePrice:$35; Gradient:+$0F; BaseQuantity:$C0; MaskByte:$07; Units:0; Name:'Alien Items')
  );

// Данные для описания планет (Goat Soup) - точно как в оригинальном project1.lpr
  DescriptionList: array[0..35, 0..4] of string = (
(* 81 *) ('fabled', 'notable', 'well known', 'famous', 'noted'),
(* 82 *) ('very', 'mildly', 'most', 'reasonably', ''),
(* 83 *) ('ancient', #$95, 'great', 'vast', 'pink'),
(* 84 *) (#$9E' '#$9D' plantations', 'mountains', #$9C, #$94' forests', 'oceans'),
(* 85 *) ('shyness', 'silliness', 'mating traditions', 'loathing of '#$86, 'love for '#$86),
(* 86 *) ('food blenders', 'tourists', 'poetry', 'discos', #$8E),
(* 87 *) ('talking tree', 'crab', 'bat', 'lobst', #$B2),
(* 88 *) ('beset', 'plagued', 'ravaged', 'cursed', 'scourged'),
(* 89 *) (#$96' civil war', #$9B' '#$98' '#$99's', 'a '#$9B' disease', #$96' earthquakes', #$96' solar activity'),
(* 8A *) ('its '#$83' '#$84, 'the '#$B1' '#$98' '#$99, 'its inhabitants'' '#$9A' '#$85, #$A1, 'its '#$8D' '#$8E),
(* 8B *) ('juice', 'brandy', 'water', 'brew', 'gargle blasters'),
(* 8C *) (#$B2, #$B1' '#$99, #$B1' '#$B2, #$B1' '#$9B, #$9B' '#$B2),
(* 8D *) ('fabulous', 'exotic', 'hoopy', 'unusual', 'exciting'),
(* 8E *) ('cuisine', 'night life', 'casinos', 'sit coms', ' '#$A1' '),
(* 8F *) (#$B0, 'The planet '#$B0, 'The world '#$B0, 'This planet', 'This world'),
(* 90 *) ('n unremarkable', ' boring', ' dull', ' tedious', ' revolting'),
(* 91 *) ('planet', 'world', 'place', 'little planet', 'dump'),
(* 92 *) ('wasp', 'moth', 'grub', 'ant', #$B2),
(* 93 *) ('poet', 'arts graduate', 'yak', 'snail', 'slug'),
(* 94 *) ('tropical', 'dense', 'rain', 'impenetrable', 'exuberant'),
(* 95 *) ('funny', 'wierd', 'unusual', 'strange', 'peculiar'),
(* 96 *) ('frequent', 'occasional', 'unpredictable', 'dreadful', 'deadly'),
(* 97 *) (#$82' '#$81' for '#$8A, #$82' '#$81' for '#$8A' and '#$8A, #$88' by '#$89, #$82' '#$81' for '#$8A' but '#$88' by '#$89, 'a'#$90' '#$91),
(* 98 *) (#$9B, 'mountain', 'edible', 'tree', 'spotted'),
(* 99 *) (#$9F, #$A0, #$87'oid', #$93, #$92),
(* 9A *) ('ancient', 'exceptional', 'eccentric', 'ingrained', #$95),
(* 9B *) ('killer', 'deadly', 'evil', 'lethal', 'vicious'),
(* 9C *) ('parking meters', 'dust clouds', 'ice bergs', 'rock formations', 'volcanoes'),
(* 9D *) ('plant', 'tulip', 'banana', 'corn', #$B2'weed'),
(* 9E *) (#$B2, #$B1' '#$B2, #$B1' '#$9B, 'inhabitant', #$B1' '#$B2),
(* 9F *) ('shrew', 'beast', 'bison', 'snake', 'wolf'),
(* A0 *) ('leopard', 'cat', 'monkey', 'goat', 'fish'),
(* A1 *) (#$8C' '#$8B, #$B1' '#$9F' '#$A2, 'its '#$8D' '#$A0' '#$A2, #$A3' '#$A4, #$8C' '#$8B),
(* A2 *) ('meat', 'cutlet', 'steak', 'burgers', 'soup'),
(* A3 *) ('ice', 'mud', 'Zero-G', 'vacuum', #$B1' ultra'),
(* A4 *) ('hockey', 'cricket', 'karate', 'polo', 'tennis')
  );


{ TEliteUniverse }

// Инициализация генератора случайных чисел
procedure TEliteUniverse.InitRand(Seed: Cardinal);
begin
  RandSeed := Seed;
  FLastRand := Seed - 1;
  FNativeRand := False;
end;

// Генерация случайного слова (0-65535)
function TEliteUniverse.RandomWord: Integer;
var
  R: Integer;
begin
  if FNativeRand then
    R := Random(65536)
  else
  begin
    // Алгоритм из оригинальной игры Elite
    R := (((((((((((FLastRand shl 3) - FLastRand) shl 3)
        + FLastRand) shl 1) + FLastRand) shl 4)
        - FLastRand) shl 1) - FLastRand) + $E60)
        and $7FFFFFFF;
    FLastRand := R - 1;
  end;
  Result := R;
end;

// Генерация случайного байта (0-255)
function TEliteUniverse.RandomByte: Byte;
begin
  Result := RandomWord and $FF;
end;

// Перемешивание начального числа для генерации названий планет
procedure TEliteUniverse.TwistSeed(var S: TGalaxySeed);
var
  Temp: Word;
begin
  Temp := S.W0 + S.W1 + S.W2;
  S.W0 := S.W1;
  S.W1 := S.W2;
  S.W2 := Temp;
end;

// Циклический сдвиг байта влево
function TEliteUniverse.RotateLeft(X: Word): Word;
var
  Temp: Word;
begin
  Temp := X and $80;
  Result := (2 * (X and $7F)) + (Temp shr 7);
end;

// Преобразование слова для генерации следующей галактики
function TEliteUniverse.Twist(X: Word): Word;
begin
  Result := (256 * RotateLeft((X shr 8) and $FF)) + RotateLeft(X and $FF);
end;

// Внутренний переход к следующей галактике (изменяет FSeed)
procedure TEliteUniverse.AdvanceGalaxy;
begin
  FSeed.W0 := Twist(FSeed.W0);
  FSeed.W1 := Twist(FSeed.W1);
  FSeed.W2 := Twist(FSeed.W2);
end;

// Создание планеты из начального числа
{function TEliteUniverse.GeneratePlanet(var S: TGalaxySeed): TPlanet;
var
  Pair1, Pair2, Pair3, Pair4: Cardinal;
  LongNameFlag: Word;
  TempSeed: TGalaxySeed;
begin
  TempSeed := S;
  LongNameFlag := TempSeed.W0 and $40;

  // Координаты планеты
  Result.X := (TempSeed.W1 shr 8) and $FF;
  Result.Y := (TempSeed.W0 shr 8) and $FF;

  // Тип правительства
  Result.Government := (TempSeed.W1 shr 3) and $07;

  // Тип экономики
  Result.Economy := (TempSeed.W0 shr 8) and $07;
  if (Result.Government <= 1) then
    Result.Economy := Result.Economy or $02;

  // Уровень технологий
  Result.TechLevel := ((TempSeed.W1 shr 8) and $03) + (Result.Economy xor $07);
  Inc(Result.TechLevel, Result.Government shr 1);
  if (Result.Government and $01 = 1) then
    Inc(Result.TechLevel);

  // Население
  Result.Population := Result.TechLevel * 4 + Result.Economy;
  Inc(Result.Population, Result.Government + 1);

  // Производительность
  Result.Productivity := ((Result.Economy xor $07) + 3) * (Result.Government + 4);
  Result.Productivity := Result.Productivity * (Result.Population * 8);

  // Радиус
  Result.Radius := (((TempSeed.W2 shr 8) and $0F) + 11) * 256 + Result.X;

  // Сохраняем начальное число для описания
  Result.Seed.A := TempSeed.W1 and $FF;
  Result.Seed.B := (TempSeed.W1 shr 8) and $FF;
  Result.Seed.C := TempSeed.W2 and $FF;
  Result.Seed.D := (TempSeed.W2 shr 8) and $FF;

  // Генерация названия планеты
  Pair1 := 2 * (((TempSeed.W2) shr 8) and $1F);
  TwistSeed(TempSeed);
  Pair2 := 2 * (((TempSeed.W2) shr 8) and $1F);
  TwistSeed(TempSeed);
  Pair3 := 2 * (((TempSeed.W2) shr 8) and $1F);
  TwistSeed(TempSeed);
  Pair4 := 2 * (((TempSeed.W2) shr 8) and $1F);
  TwistSeed(TempSeed);

  Result.Name := '';
  Result.Name := Result.Name + Pairs[Pair1];
  Result.Name := Result.Name + Pairs[Pair1 + 1];
  Result.Name := Result.Name + Pairs[Pair2];
  Result.Name := Result.Name + Pairs[Pair2 + 1];
  Result.Name := Result.Name + Pairs[Pair3];
  Result.Name := Result.Name + Pairs[Pair3 + 1];

  if (LongNameFlag <> 0) then
  begin
    Result.Name := Result.Name + Pairs[Pair4];
    Result.Name := Result.Name + Pairs[Pair4 + 1];
  end;

  // Удаляем точки из названия
  Result.Name := StringReplace(Result.Name, '.', '', [rfReplaceAll]);

  S := TempSeed;
end; }

// Создание планеты из начального числа
function TEliteUniverse.GeneratePlanet(var S: TGalaxySeed; PlanetIndex: Integer): TPlanet;
var
  Pair1, Pair2, Pair3, Pair4: Cardinal;
  LongNameFlag: Word;
  TempSeed: TGalaxySeed;
  PlanetType: TPlanetType;
  SeedValue: Integer;
  Rnd: Single;
begin
  TempSeed := S;
  LongNameFlag := TempSeed.W0 and $40;

  // Координаты планеты
  Result.X := (TempSeed.W1 shr 8) and $FF;
  Result.Y := (TempSeed.W0 shr 8) and $FF;

  // Тип правительства
  Result.Government := (TempSeed.W1 shr 3) and $07;

  // Тип экономики
  Result.Economy := (TempSeed.W0 shr 8) and $07;
  if (Result.Government <= 1) then
    Result.Economy := Result.Economy or $02;

  // Уровень технологий
  Result.TechLevel := ((TempSeed.W1 shr 8) and $03) + (Result.Economy xor $07);
  Inc(Result.TechLevel, Result.Government shr 1);
  if (Result.Government and $01 = 1) then
    Inc(Result.TechLevel);

  // Население
  Result.Population := Result.TechLevel * 4 + Result.Economy;
  Inc(Result.Population, Result.Government + 1);

  // Производительность
  Result.Productivity := ((Result.Economy xor $07) + 3) * (Result.Government + 4);
  Result.Productivity := Result.Productivity * (Result.Population * 8);

  // Радиус
  Result.Radius := (((TempSeed.W2 shr 8) and $0F) + 11) * 256 + Result.X;

  // Сохраняем начальное число для описания
  Result.Seed.A := TempSeed.W1 and $FF;
  Result.Seed.B := (TempSeed.W1 shr 8) and $FF;
  Result.Seed.C := TempSeed.W2 and $FF;
  Result.Seed.D := (TempSeed.W2 shr 8) and $FF;

  // Генерация названия планеты
  Pair1 := 2 * (((TempSeed.W2) shr 8) and $1F);
  TwistSeed(TempSeed);
  Pair2 := 2 * (((TempSeed.W2) shr 8) and $1F);
  TwistSeed(TempSeed);
  Pair3 := 2 * (((TempSeed.W2) shr 8) and $1F);
  TwistSeed(TempSeed);
  Pair4 := 2 * (((TempSeed.W2) shr 8) and $1F);
  TwistSeed(TempSeed);

  Result.Name := '';
  Result.Name := Result.Name + Pairs[Pair1];
  Result.Name := Result.Name + Pairs[Pair1 + 1];
  Result.Name := Result.Name + Pairs[Pair2];
  Result.Name := Result.Name + Pairs[Pair2 + 1];
  Result.Name := Result.Name + Pairs[Pair3];
  Result.Name := Result.Name + Pairs[Pair3 + 1];

  if (LongNameFlag <> 0) then
  begin
    Result.Name := Result.Name + Pairs[Pair4];
    Result.Name := Result.Name + Pairs[Pair4 + 1];
  end;

  // Удаляем точки из названия
  Result.Name := StringReplace(Result.Name, '.', '', [rfReplaceAll]);

  S := TempSeed;

  // Генерация климатических параметров
  // Используем Seed для детерминированной генерации
  SeedValue := Result.Seed.A + Result.Seed.B * 256 + Result.Seed.C * 65536 + Result.Seed.D * 16777216;
  RandSeed := SeedValue;

  // Определяем тип планеты (нужно передавать индекс, но для генерации используем параметры)
  // Временно определяем по экономике и правительству
  PlanetType := GetPlanetTypeByParams(Result);

  case PlanetType of
    ptDesert:
      begin
        Result.Temperature := 0.0;
        Result.SeaLevel := -0.30 + Random * 0.60; // от -0.30 до 0.30
      end;
    ptTropical:
      begin
        Result.Temperature := 0.0;
        Result.SeaLevel := 0.10 + Random * 0.20; // от 0.10 до 0.30
      end;
    ptSubtropical:
      begin
        Result.Temperature := 0.0;
        Result.SeaLevel := 0.10 + Random * 0.20; // от 0.10 до 0.30
      end;
    ptForest:
      begin
        Result.Temperature := 0.0;//0.40 + Random * 0.10; // от 0.40 до 0.50
        Result.SeaLevel := 0.10 + Random * 0.30; // от 0.10 до 0.40
      end;
    ptVolcanic:
      begin
        Result.Temperature := 0.0;
        Result.SeaLevel := -0.30 + Random * 0.60; // от -0.30 до 0.30
      end;
    ptOcean:
      begin
        Result.Temperature := 0.0;
        Result.SeaLevel := -0.06 + Random * 0.06; // от 0 до -0.06 (отрицательное)
        if Result.SeaLevel > 0 then
          Result.SeaLevel := -Result.SeaLevel; // гарантируем отрицательное значение
      end;
  else
    Result.Temperature := 0.0;
    Result.SeaLevel := 0.0;
  end;

  // Определение типа станции по TechLevel
  // Lave (индекс 7) — всегда Coriolis
  if PlanetIndex = NUMBER_LAVE then
    Result.StationType := stCoriolis
  else if Result.TechLevel >= 12 then
    Result.StationType := stIcosahedron
  else if Result.TechLevel >= 10 then
    Result.StationType := stDodecahedron
  else
    Result.StationType := stCoriolis;
end;

// Генерация рыночных цен и количества
function TEliteUniverse.GenerateMarket(Fluctuation: Byte;
  const Planet: TPlanet): TMarket;
var
  i: Integer;
  Q, Product, Changing: Integer;
begin
  for i := 0 to LAST_TRADE do
  begin
    Product := Planet.Economy * FCommodities[i].Gradient;
    Changing := Fluctuation and FCommodities[i].MaskByte;
    Q := (FCommodities[i].BaseQuantity + Changing - Product) and $FF;
    if (Q and $80 <> 0) then
      Q := 0;
    Result.Quantity[i] := Q and $3F;

    Q := (FCommodities[i].BasePrice + Changing + Product) and $FF;
    Result.Price[i] := Q * 4;
  end;
  // Инопланетные товары недоступны
  Result.Quantity[ALIEN_ITEMS] := 0;
end;
 function LoCase(Ch: Char): Char;
begin
  if (Ch >= 'A') and (Ch <= 'Z') then Result := Char(Byte(Ch) + 32) else Result := Ch;
end;



 // Генерация описания планеты (Goat Soup)
 function TEliteUniverse.GenerateDescription(const Planet: TPlanet): string;

   // Функция GenRnd из оригинального project1.lpr
   function GenRnd(var Seed: TFastSeed): Integer;
   var
     A, X: Integer;
   begin
     X := (Seed.A * 2) and $FF;
     A := X + Seed.C;
     if (Seed.A > 127) then Inc(A);
     Seed.A := A and $FF;
     Seed.C := X;

     A := A div 256;  // carry from above
     X := Seed.B;
     A := (A + X + Seed.D) and $FF;
     Seed.B := A;
     Seed.D := X;

     Result := A;
   end;

   // Функция GoatSoup0 из оригинального project1.lpr
   function GoatSoup0(const Source: string; var Seed: TFastSeed; const Planet: TPlanet): string;
   var
     X, F, Len, P, Rnd, R: Integer;
     C: Char;
     S: string;
   begin
     Result := '';
     P := 1;
     while P <= Length(Source) do
     begin
       C := Source[P];
       Inc(P);

       if (C < #$80) then
         Result := Result + C
       else
       begin
         if (C <= #$A4) then
         begin
           Rnd := GenRnd(Seed);
           R := 0;
           if (Rnd >= $33) then Inc(R);
           if (Rnd >= $66) then Inc(R);
           if (Rnd >= $99) then Inc(R);
           if (Rnd >= $CC) then Inc(R);
           Result := Result + GoatSoup0(DescriptionList[Byte(C) - $81, R], Seed, Planet);
         end
         else
         begin
           // get planet name
           S := Planet.Name;
           S[1] := UpCase(S[1]);
           for F := 2 to Length(S) do
             S[F] := LoCase(S[F]);

           case C of
             #$B0: Result := Result + S;
             #$B1:  // <planet name>ian
               begin
                 Result := Result + S[1];
                 for F := 2 to Length(S) do
                 begin
                   if (F <> Length(S)) or ((S[F] <> 'e') and (S[F] <> 'i')) then
                     Result := Result + S[F];
                 end;
                 Result := Result + 'ian';
               end;
             #$B2: // random name
               begin
                 Len := GenRnd(Seed) and $03;
                 for F := 0 to Len do
                 begin
                   X := GenRnd(Seed) and $3E;
                   if (Pairs0[X] <> '.') then
                     Result := Result + Pairs0[X];
                   if (F <> 0) and (Pairs0[X + 1] <> '.') then
                     Result := Result + Pairs0[X + 1];
                 end;
               end;
           end;
         end;
       end;
     end;
   end;

 var
   DescSeed: TFastSeed;
   TempStr: string;
   P: Integer;
 begin
   DescSeed := Planet.Seed;

   // Используем тот же шаблон что и в оригинале: #$8F' is '#$97'.'
   TempStr := GoatSoup0(#$8F' is '#$97'.', DescSeed, Planet);

   // Удаляем лишние пробелы как в оригинале
   Result := TempStr;
   P := 1;
   while (P < Length(Result)) do
   begin
     if (Result[P] = ' ') and (Result[P + 1] = ' ') then
       Delete(Result, P, 1)
     else if (Result[P] = ' ') and (Result[P + 1] = '.') then
       Delete(Result, P, 1)
     else
       Inc(P);
   end;
   Result := Trim(Result);
 end;

 {
 // Генерация описания планеты (Goat Soup)
 function TEliteUniverse.GenerateDescription(const Planet: TPlanet): string;

   // Функция GenRnd из оригинального project1.lpr
   function GenRnd(var Seed: TFastSeed): Integer;
   var
     A, X: Integer;
   begin
     X := (Seed.A * 2) and $FF;
     A := X + Seed.C;
     if (Seed.A > 127) then Inc(A);
     Seed.A := A and $FF;
     Seed.C := X;

     A := A div 256;  // carry from above
     X := Seed.B;
     A := (A + X + Seed.D) and $FF;
     Seed.B := A;
     Seed.D := X;

     Result := A;
   end;

   // Функция для получения байта из строки по позиции
   function GetByteAt(const S: string; Index: Integer): Byte;
   begin
     if Index <= Length(S) then
       Result := Ord(S[Index])
     else
       Result := 0;
   end;

   // Функция GoatSoup0 - исправленная версия
   function GoatSoup0(const Source: string; var Seed: TFastSeed; const Planet: TPlanet): string;
   var
     X, F, Len, Pos, Rnd, R: Integer;
     CurrentByte: Byte;
     S: string;
   begin
     Result := '';
     Pos := 1;

     while Pos <= Length(Source) do
     begin
       CurrentByte := Ord(Source[Pos]);
       Inc(Pos);

       // Обработка ASCII символов и управляющих кодов
       if CurrentByte < $80 then
       begin
         // Обычный ASCII символ
         Result := Result + Char(CurrentByte);
       end
       else if (CurrentByte >= $81) and (CurrentByte <= $A4) then
       begin
         // Коды $81-$A4 - ссылки на DescriptionList
         Rnd := GenRnd(Seed);
         R := 0;
         if (Rnd >= $33) then Inc(R);
         if (Rnd >= $66) then Inc(R);
         if (Rnd >= $99) then Inc(R);
         if (Rnd >= $CC) then Inc(R);
         Result := Result + GoatSoup0(DescriptionList[CurrentByte - $81, R], Seed, Planet);
       end
       else if (CurrentByte >= $B0) and (CurrentByte <= $B2) then
       begin
         // Коды $B0, $B1, $B2 - название планеты
         case CurrentByte of
           $B0: // название планеты
             begin
               S := Planet.Name;
               if Length(S) > 0 then
               begin
                 S[1] := UpCase(S[1]);
                 for F := 2 to Length(S) do
                   S[F] := LoCase(S[F]);
               end;
               Result := Result + S;
             end;
           $B1:  // <planet name>ian (например Lave -> Lavian)
             begin
               S := Planet.Name;
               if Length(S) > 0 then
               begin
                 S[1] := UpCase(S[1]);
                 for F := 2 to Length(S) do
                   S[F] := LoCase(S[F]);

                 // Оригинальная логика Elite:
                 // Убираем последнюю букву если это 'e' или 'i'
                 // Lave -> Lav, Leesti -> Leest, Zaonce -> Zaonc, Riedquat -> Riedquat (не меняется)
                 if Length(S) > 1 then
                 begin
                   if (S[Length(S)] = 'e') or (S[Length(S)] = 'i') then
                     SetLength(S, Length(S) - 1);
                 end;
               end;
               Result := Result + S + 'ian';
             end;
           $B2: // случайное имя
             begin
               Len := GenRnd(Seed) and $03;
               for F := 0 to Len do
               begin
                 X := GenRnd(Seed) and $3E;
                 if (Pairs0[X] <> '.') then
                   Result := Result + Pairs0[X];
                 if (F <> 0) and (Pairs0[X + 1] <> '.') then
                   Result := Result + Pairs0[X + 1];
               end;
             end;
         end;
       end
       else
       begin
         // Для UTF-8 символов (кириллица и другие многобайтовые символы)
         if CurrentByte and $80 <> 0 then
         begin
           // Определяем длину UTF-8 символа
           if (CurrentByte and $E0) = $C0 then
             Len := 2  // 2-байтовый UTF-8
           else if (CurrentByte and $F0) = $E0 then
             Len := 3  // 3-байтовый UTF-8
           else if (CurrentByte and $F8) = $F0 then
             Len := 4  // 4-байтовый UTF-8
           else
             Len := 1;

           // Собираем полный UTF-8 символ
           S := Copy(Source, Pos - 1, Len);
           Result := Result + S;

           // Пропускаем остальные байты символа
           Dec(Pos);
           Inc(Pos, Len);
         end
         else
         begin
           Result := Result + Char(CurrentByte);
         end;
       end;
     end;
   end;

 var
   DescSeed: TFastSeed;
   TempStr: string;
   P: Integer;
 begin
   DescSeed := Planet.Seed;

   // Используем тот же шаблон что и в оригинале: #$8F' is '#$97'.'
   TempStr := GoatSoup0(#$8F' is '#$97'.', DescSeed, Planet);

   // Удаляем лишние пробелы
   Result := TempStr;
   P := 1;
   while (P < Length(Result)) do
   begin
     if (Result[P] = ' ') and (Result[P + 1] = ' ') then
       Delete(Result, P, 1)
     else if (Result[P] = ' ') and (Result[P + 1] = '.') then
       Delete(Result, P, 1)
     else
       Inc(P);
   end;
   Result := Trim(Result);
 end;
  }


constructor TEliteUniverse.Create;
var
  i: Integer;
begin
  inherited Create;

  InitEquipmentDefs;
  InitShipDefs;

  // Копируем данные о товарах
  for i := 0 to LAST_TRADE do
    FCommodities[i] := TradeGoodsData[i];

  // Инициализация игрока
  FPlayer.Cash := 1000;           // 100.0 CR
  FPlayer.Fuel := MAX_FUEL;       // Полный бак
  FPlayer.CargoCapacity := 20;    // 20 тонн груза
  FillChar(FPlayer.Cargo, SizeOf(FPlayer.Cargo), 0);

  FPlayer.ShipIndex := 0;         // Cobra Mk3
  FPlayer.EquipmentCount := 0;
  FillChar(FPlayer.InstalledEquipment, SizeOf(FPlayer.InstalledEquipment), 0);
  FPlayer.ForwardWeapon := ltPulse;
  FPlayer.AftWeapon := ltNone;
  FPlayer.PortWeapon := ltNone;
  FPlayer.StarboardWeapon := ltNone;
  FPlayer.MissileCount := 0;
  FPlayer.HardenedMissiles := 0;
  FPlayer.PassengerBerths := 0;
  FPlayer.PassengerCount := 0;
  FillChar(FPlayer.Passengers, SizeOf(FPlayer.Passengers), 0);
  FPlayer.KillCount := 0;
  FPlayer.Rating := ratHarmless;
  FPlayer.FuelScoops := False;
  FPlayer.FuelInjectors := False;
  FPlayer.ECM := False;
  FPlayer.EscapePod := False;
  FPlayer.DockingComputer := False;
  FPlayer.CloakingDevice := False;
  FPlayer.EnergyRechargeMultiplier := 1.0;

  // Инициализация ГСЧ
  InitRand(12345);

  // Генерируем первую галактику
  BuildGalaxy(1);

  // Устанавливаем текущую планету ПОСЛЕ генерации галактики
  FPlayer.CurrentPlanet := NUMBER_LAVE;
  FPlayer.GalaxyNumber := 1;

  // Обновляем рынок для текущей планеты
  UpdateMarket;
end;

destructor TEliteUniverse.Destroy;
begin
  inherited Destroy;
end;

procedure TEliteUniverse.BuildGalaxy(GalaxyNum: Integer; LoadDescriptions: Boolean = True);
var
  i: Integer;
  GalCount: Integer;
begin
  // Инициализация начального числа для галактики 1
  FSeed.W0 := BASE0;
  FSeed.W1 := BASE1;
  FSeed.W2 := BASE2;

  // Переход к нужной галактике
  for GalCount := 2 to GalaxyNum do
    AdvanceGalaxy;

  // Генерация всех планет галактики
  for i := 0 to GALAXY_SIZE - 1 do
    FGalaxy[i] := GeneratePlanet(FSeed, i);

  FCurrentGalaxy := GalaxyNum;

  // Загрузка описаний, если требуется
  if LoadDescriptions and (FDescriptionFile <> '') then
    LoadDescriptionsFromFile(FDescriptionFile);
end;

// Публичный переход к следующей галактике
procedure TEliteUniverse.NextGalaxy;
begin
  Inc(FCurrentGalaxy);
  if FCurrentGalaxy > 8 then
    FCurrentGalaxy := 1;
  BuildGalaxy(FCurrentGalaxy);
  FPlayer.GalaxyNumber := FCurrentGalaxy;
end;

// Получить данные планеты по индексу
function TEliteUniverse.GetPlanet(Index: Integer): TPlanet;
begin
  if (Index >= 0) and (Index < GALAXY_SIZE) then
    Result := FGalaxy[Index]
  else
    FillChar(Result, SizeOf(Result), 0);
end;

// Найти планету по имени
function TEliteUniverse.FindPlanetByName(const Name: string): Integer;
var
  i: Integer;
  UpperName: string;
begin
  Result := -1;
  UpperName := UpperCase(Trim(Name));

  for i := 0 to GALAXY_SIZE - 1 do
  begin
    if Pos(UpperName, UpperCase(FGalaxy[i].Name)) = 1 then
    begin
      if Result = -1 then
        Result := i
      else
      begin
        // Если найдено несколько, выбираем ближайшую
        if DistanceBetween(i, FPlayer.CurrentPlanet) <
           DistanceBetween(Result, FPlayer.CurrentPlanet) then
          Result := i;
      end;
    end;
  end;
end;

// Получить название планеты
function TEliteUniverse.GetPlanetName(Index: Integer): string;
begin
  if (Index >= 0) and (Index < GALAXY_SIZE) then
    Result := FGalaxy[Index].Name
  else
    Result := '';
end;

// Получить название экономики
function TEliteUniverse.GetPlanetEconomy(Index: Integer): string;
begin
  if (Index >= 0) and (Index < GALAXY_SIZE) then
    Result := EconomyNames[FGalaxy[Index].Economy]
  else
    Result := '';
end;

// Получить название правительства
function TEliteUniverse.GetPlanetGovernment(Index: Integer): string;
begin
  if (Index >= 0) and (Index < GALAXY_SIZE) then
    Result := GovernmentNames[FGalaxy[Index].Government]
  else
    Result := '';
end;

// Обновленный метод получения описания (использует массив с учетом галактики)
function TEliteUniverse.GetPlanetDescription(Index: Integer): string;
begin
  if (Index >= 0) and (Index < GALAXY_SIZE) then
  begin
    // Если описание есть в массиве для текущей галактики, используем его
    if (FDescriptions[FCurrentGalaxy, Index] <> '') then
      Result := FDescriptions[FCurrentGalaxy, Index]
    else
      Result := GenerateDescription(FGalaxy[Index]);
  end
  else
    Result := '';
end;

procedure TEliteUniverse.SetDescriptionFile(const Filename: string);
begin
  FDescriptionFile := Filename;
end;

// Загрузка описаний из файла в массив
procedure TEliteUniverse.LoadDescriptionsFromFile(const Filename: string);
var
  DescList: TStringList;
  Line: string;
  Parts: TStringList;
  GalaxyNum, PlanetIdx: Integer;
  i, j: Integer;
begin
  // Инициализируем массив пустыми строками
  for i := 1 to 8 do
    for j := 0 to GALAXY_SIZE - 1 do
      FDescriptions[i, j] := '';

  if not FileExists(Filename) then
    Exit;

  DescList := TStringList.Create;
  Parts := TStringList.Create;
  Parts.Delimiter := ':';
  Parts.StrictDelimiter := True;

  try
    DescList.LoadFromFile(Filename);

    for Line in DescList do
    begin
      // Разбиваем строку по разделителю ':'
      Parts.DelimitedText := Line;

      // Ожидаем формат "galaxy:planet:description"
      if Parts.Count >= 3 then
      begin
        GalaxyNum := StrToIntDef(Trim(Parts[0]), -1);
        PlanetIdx := StrToIntDef(Trim(Parts[1]), -1);

        if (GalaxyNum >= 1) and (GalaxyNum <= 8) and
           (PlanetIdx >= 0) and (PlanetIdx < GALAXY_SIZE) then
        begin
          // Объединяем оставшиеся части (описание может содержать ':')
          FDescriptions[GalaxyNum, PlanetIdx] := Trim(Copy(Line, Pos(':', Line, Pos(':', Line) + 1) + 1, MaxInt));
        end;
      end;
    end;
  finally
    DescList.Free;
    Parts.Free;
  end;

  FDescriptionFile := Filename;
end;

// Расстояние между планетами (в 0.1 LY)
function TEliteUniverse.DistanceBetween(Index1, Index2: Integer): Integer;
var
  dx, dy: Integer;
begin
  dx := FGalaxy[Index1].X - FGalaxy[Index2].X;
  dy := FGalaxy[Index1].Y - FGalaxy[Index2].Y;
  // Формула из оригинальной игры: 4 * sqrt(X^2 + Y^2/4)
  Result := Round(4 * Sqrt(dx * dx + dy * dy / 4));
end;

// Можно ли прыгнуть
function TEliteUniverse.CanJump(FromIdx, ToIdx: Integer): Boolean;
begin
  Result := DistanceBetween(FromIdx, ToIdx) <= FPlayer.Fuel;
end;

// Стоимость прыжка в топливе
function TEliteUniverse.GetJumpFuelCost(FromIdx, ToIdx: Integer): Integer;
begin
  Result := DistanceBetween(FromIdx, ToIdx);
end;

// Обновить текущий рынок
procedure TEliteUniverse.UpdateMarket;
var
  Fluctuation: Byte;
begin
  Fluctuation := RandomByte;
  FCurrentMarket := GenerateMarket(Fluctuation, FGalaxy[FPlayer.CurrentPlanet]);
end;

// Получить цену товара
function TEliteUniverse.GetPrice(GoodIndex: Integer): Integer;
begin
  if (GoodIndex >= 0) and (GoodIndex <= LAST_TRADE) then
    Result := FCurrentMarket.Price[GoodIndex]
  else
    Result := 0;
end;

// Получить количество товара
function TEliteUniverse.GetQuantity(GoodIndex: Integer): Integer;
begin
  if (GoodIndex >= 0) and (GoodIndex <= LAST_TRADE) then
    Result := FCurrentMarket.Quantity[GoodIndex]
  else
    Result := 0;
end;

// Можно ли купить товар
function TEliteUniverse.CanBuy(GoodIndex, Amount: Integer): Boolean;
var
  TotalCost: Integer;
begin
  if (GoodIndex < 0) or (GoodIndex > LAST_TRADE) then
    Exit(False);

  TotalCost := Amount * FCurrentMarket.Price[GoodIndex];
  Result := (Amount <= FCurrentMarket.Quantity[GoodIndex]) and
            (TotalCost <= FPlayer.Cash);

  if (FCommodities[GoodIndex].Units = 0) then
    Result := Result and (Amount <= GetFreeCargoSpace);
end;

// Можно ли продать товар
function TEliteUniverse.CanSell(GoodIndex, Amount: Integer): Boolean;
begin
  if (GoodIndex < 0) or (GoodIndex > LAST_TRADE) then
    Exit(False);

  Result := Amount <= FPlayer.Cargo[GoodIndex];
end;

// Купить товар (возвращает фактически купленное количество)
function TEliteUniverse.BuyGoods(GoodIndex, Amount: Integer): Integer;
var
  BuyAmount, TotalCost: Integer;
begin
  Result := 0;
  if not CanBuy(GoodIndex, Amount) then
    Exit;

  BuyAmount := Amount;

  // Проверка на тоннаж
  if (FCommodities[GoodIndex].Units = 0) then
    BuyAmount := Min(BuyAmount, GetFreeCargoSpace);

  // Проверка на деньги
  TotalCost := BuyAmount * FCurrentMarket.Price[GoodIndex];
  if TotalCost > FPlayer.Cash then
    BuyAmount := FPlayer.Cash div FCurrentMarket.Price[GoodIndex];

  // Проверка на доступность
  BuyAmount := Min(BuyAmount, FCurrentMarket.Quantity[GoodIndex]);

  if BuyAmount > 0 then
  begin
    Dec(FCurrentMarket.Quantity[GoodIndex], BuyAmount);
    Inc(FPlayer.Cargo[GoodIndex], BuyAmount);
    Dec(FPlayer.Cash, BuyAmount * FCurrentMarket.Price[GoodIndex]);
    Result := BuyAmount;
  end;
end;

// Продать товар (возвращает фактически проданное количество)
function TEliteUniverse.SellGoods(GoodIndex, Amount: Integer): Integer;
var
  SellAmount: Integer;
begin
  Result := 0;
  if not CanSell(GoodIndex, Amount) then
    Exit;

  SellAmount := Min(Amount, FPlayer.Cargo[GoodIndex]);

  if SellAmount > 0 then
  begin
    Dec(FPlayer.Cargo[GoodIndex], SellAmount);
    Inc(FCurrentMarket.Quantity[GoodIndex], SellAmount);
    Inc(FPlayer.Cash, SellAmount * FCurrentMarket.Price[GoodIndex]);
    Result := SellAmount;
  end;
end;

// Можно ли купить топливо
function TEliteUniverse.CanBuyFuel(Amount: Integer): Boolean;
var
  TotalCost: Integer;
begin
  TotalCost := Amount * FUEL_COST;
  Result := (FPlayer.Fuel + Amount <= MAX_FUEL) and (TotalCost <= FPlayer.Cash);
end;

// Купить топливо (возвращает фактически купленное количество)
function TEliteUniverse.BuyFuel(Amount: Integer): Integer;
var
  BuyAmount, TotalCost: Integer;
begin
  Result := 0;
  BuyAmount := Min(Amount, MAX_FUEL - FPlayer.Fuel);

  if BuyAmount > 0 then
  begin
    TotalCost := BuyAmount * FUEL_COST;
    if TotalCost > FPlayer.Cash then
      BuyAmount := FPlayer.Cash div FUEL_COST;

    if BuyAmount > 0 then
    begin
      Inc(FPlayer.Fuel, BuyAmount);
      Dec(FPlayer.Cash, BuyAmount * FUEL_COST);
      Result := BuyAmount;
    end;
  end;
end;

// Прыжок к планете
function TEliteUniverse.JumpToPlanet(Index: Integer): Boolean;
var
  Distance: Integer;
begin
  Result := False;

  if (Index < 0) or (Index >= GALAXY_SIZE) then
    Exit;

  if Index = FPlayer.CurrentPlanet then
    Exit;

  Distance := DistanceBetween(FPlayer.CurrentPlanet, Index);

  if Distance > FPlayer.Fuel then
    Exit;

  Dec(FPlayer.Fuel, Distance);
  FPlayer.CurrentPlanet := Index;
  UpdateMarket;
  Result := True;
end;

// Установить деньги игрока
procedure TEliteUniverse.SetCash(Cash: Integer);
begin
  FPlayer.Cash := Max(0, Cash);
end;

// Добавить деньги игроку
procedure TEliteUniverse.AddCash(Amount: Integer);
begin
  FPlayer.Cash := Max(0, FPlayer.Cash + Amount);
end;

// Получить деньги игрока
function TEliteUniverse.GetCash: Integer;
begin
  Result := FPlayer.Cash;
end;

// Получить деньги как число с плавающей точкой
function TEliteUniverse.GetCashFloat: Single;
begin
  Result := FPlayer.Cash / 10.0;
end;

// Получить топливо в LY
function TEliteUniverse.GetFuel: Single;
begin
  Result := FPlayer.Fuel / 10.0;
end;

// Установить топливо
procedure TEliteUniverse.SetFuel(Fuel: Single);
begin
  FPlayer.Fuel := EnsureRange(Round(Fuel * 10), 0, MAX_FUEL);
end;

// Получить свободное место в трюме
function TEliteUniverse.GetFreeCargoSpace: Integer;
var
  i: Integer;
  Used: Integer;
begin
  Used := 0;
  for i := 0 to LAST_TRADE do
    if FCommodities[i].Units = 0 then
      Inc(Used, FPlayer.Cargo[i]);

  Result := FPlayer.CargoCapacity - Used;
  if Result < 0 then Result := 0;
end;

// Получить общий вес груза
function TEliteUniverse.GetCargoTotal: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to LAST_TRADE do
    if FCommodities[i].Units = 0 then
      Inc(Result, FPlayer.Cargo[i]);
end;

// Получить количество конкретного груза
function TEliteUniverse.GetCargoAmount(GoodIndex: Integer): Integer;
begin
  if (GoodIndex >= 0) and (GoodIndex <= LAST_TRADE) then
    Result := FPlayer.Cargo[GoodIndex]
  else
    Result := 0;
end;

// Получить название товара
function TEliteUniverse.GetTradeGoodName(Index: Integer): string;
begin
  if (Index >= 0) and (Index <= LAST_TRADE) then
    Result := FCommodities[Index].Name
  else
    Result := '';
end;

// Получить единицу измерения товара
function TEliteUniverse.GetTradeGoodUnit(Index: Integer): string;
begin
  if (Index >= 0) and (Index <= LAST_TRADE) then
    Result := UnitNames[FCommodities[Index].Units]
  else
    Result := '';
end;

// Получить количество товаров
function TEliteUniverse.GetTradeGoodCount: Integer;
begin
  Result := LAST_TRADE + 1;
end;

// Получить номер галактики
function TEliteUniverse.GetGalaxyNumber: Integer;
begin
  Result := FCurrentGalaxy;
end;

// Получить индекс текущей планеты
function TEliteUniverse.GetCurrentPlanetIndex: Integer;
begin
  Result := FPlayer.CurrentPlanet;
end;

// Установить текущую планету
procedure TEliteUniverse.SetCurrentPlanet(Index: Integer);
begin
  if (Index >= 0) and (Index < GALAXY_SIZE) then
  begin
    FPlayer.CurrentPlanet := Index;
    UpdateMarket;
  end;
end;



// Получить данные текущей планеты
function TEliteUniverse.GetCurrentPlanet: TPlanet;
begin
  Result := FGalaxy[FPlayer.CurrentPlanet];
end;

// Получить список планет в радиусе
procedure TEliteUniverse.GetPlanetsInRange(Range: Integer;
  var Indices: array of Integer; var Count: Integer);
var
  i: Integer;
  Dist: Integer;
  MaxCount: Integer;
begin
  Count := 0;
  MaxCount := Length(Indices);

  for i := 0 to GALAXY_SIZE - 1 do
  begin
    if i = FPlayer.CurrentPlanet then
      Continue;

    Dist := DistanceBetween(FPlayer.CurrentPlanet, i);
    if Dist <= Range then
    begin
      if Count < MaxCount then
      begin
        Indices[Count] := i;
        Inc(Count);
      end
      else
        Break;
    end;
  end;
end;

// Определение типа станции
function TEliteUniverse.GetStationType(PlanetIndex: Integer): TStationType;
begin
  if (PlanetIndex < 0) or (PlanetIndex >= GALAXY_SIZE) then
  begin
    Result := stCoriolis;
    Exit;
  end;

  Result := FGalaxy[PlanetIndex].StationType;
end;

// Получить название типа станции
function TEliteUniverse.GetStationTypeName(PlanetIndex: Integer): string;
begin
  case GetStationType(PlanetIndex) of
    stCoriolis:     Result := 'Coriolis';
    stDodecahedron: Result := 'Dodecahedron';
    stIcosahedron:  Result := 'Icosahedron';
  end;
end;

function TEliteUniverse.GetPlanetType(PlanetIndex: Integer): TPlanetType;
begin
  if (PlanetIndex >= 0) and (PlanetIndex < GALAXY_SIZE) then
    Result := GetPlanetTypeByParams(FGalaxy[PlanetIndex])
  else
    Result := ptDesert;
end;

// Получить название типа планеты
function TEliteUniverse.GetPlanetTypeName(PlanetIndex: Integer): string;
begin
  case GetPlanetType(PlanetIndex) of
    ptDesert:      Result := 'Desert';
    ptTropical:    Result := 'Tropical';
    ptSubtropical: Result := 'Subtropical';
    ptForest:      Result := 'Forest';
    ptVolcanic:    Result := 'Volcanic';
    ptOcean:       Result := 'Ocean';
  else
    Result := 'Unknown';
  end;
end;

function TEliteUniverse.GetPlanetTemperature(PlanetIndex: Integer): Single;
begin
  if (PlanetIndex >= 0) and (PlanetIndex < GALAXY_SIZE) then
    Result := FGalaxy[PlanetIndex].Temperature
  else
    Result := 0;
end;

function TEliteUniverse.GetPlanetSeaLevel(PlanetIndex: Integer): Single;
begin
  if (PlanetIndex >= 0) and (PlanetIndex < GALAXY_SIZE) then
    Result := FGalaxy[PlanetIndex].SeaLevel
  else
    Result := 0;
end;

// Вспомогательная функция для определения типа планеты (используется при генерации)
function TEliteUniverse.GetPlanetTypeByParams(const Planet: TPlanet): TPlanetType;
var
  Value: Integer;
begin
  Value := (Planet.Seed.A + Planet.Seed.B + Planet.Seed.C + Planet.Seed.D) mod 6;

  case Planet.Economy of
    0, 1, 2: // Industrial
      begin
        if Planet.TechLevel > 12 then
          Result := ptSubtropical
        else if Value < 2 then
          Result := ptVolcanic
        else if Value < 4 then
          Result := ptForest
        else
          Result := ptSubtropical;
      end;
    3: // Mainly Industrial
      begin
        if Value < 2 then
          Result := ptDesert
        else if Value < 4 then
          Result := ptVolcanic
        else
          Result := ptTropical;
      end;
    4, 5, 6: // Agricultural
      begin
        case Value of
          0: Result := ptDesert;
          1: Result := ptTropical;
          2: Result := ptForest;
          3: Result := ptSubtropical;
          4: Result := ptOcean;
          5: Result := ptTropical;
        else
          Result := ptTropical;
        end;
      end;
    7: // Poor Agricultural
      begin
        if Value < 2 then
          Result := ptDesert
        else if Value < 4 then
          Result := ptVolcanic
        else
          Result := ptOcean;
      end;
  else
    Result := ptDesert;
  end;

  // Корректировка по правительству
  if (Planet.Government in [0, 1]) and (Planet.TechLevel < 5) then
    Result := ptDesert;

  if (Planet.Government in [4, 5]) and (Planet.Population > 200) then
    Result := ptForest;
end;

// ===== Equipment Methods =====

function TEliteUniverse.BuyEquipment(EqID: TEquipmentType): Boolean;
var
  Price: Integer;
begin
  Result := False;
  if EqID = eqNone then Exit;

  Price := EquipmentDefs[EqID].Price;
  if FPlayer.Cash < Price then Exit;

  if not CanBuyEquipment(EqID) then Exit;

  FPlayer.Cash -= Price;
  InstallEquipment(EqID);
  Result := True;
end;

function TEliteUniverse.SellEquipment(EqID: TEquipmentType): Boolean;
var
  Price: Integer;
begin
  Result := False;
  if EqID = eqNone then Exit;
  if not HasEquipment(EqID) then Exit;

  Price := EquipmentDefs[EqID].Price div 2;
  RemoveEquipment(EqID);
  FPlayer.Cash += Price;
  Result := True;
end;

function TEliteUniverse.HasEquipment(EqID: TEquipmentType): Boolean;
begin
  case EqID of
    eqFuelScoops: Result := FPlayer.FuelScoops;
    eqFuelInjectors: Result := FPlayer.FuelInjectors;
    eqECM: Result := FPlayer.ECM;
    eqEscapePod: Result := FPlayer.EscapePod;
    eqDockingComputer: Result := FPlayer.DockingComputer;
    eqCloakingDevice: Result := FPlayer.CloakingDevice;
  else
    Result := False;
  end;
end;

function TEliteUniverse.CanBuyEquipment(EqID: TEquipmentType): Boolean;
var
  Planet: TPlanet;
begin
  Result := False;
  if EqID = eqNone then Exit;
  if FPlayer.Cash < EquipmentDefs[EqID].Price then Exit;

  Planet := GetCurrentPlanet;
  if EquipmentDefs[EqID].TechLevel > Planet.TechLevel then Exit;

  case EqID of
    eqShieldBooster, eqShieldEnhancer:
      Result := not HasEquipment(eqShieldBooster) and not HasEquipment(eqShieldEnhancer);
    eqEnergyUnit:
      Result := not HasEquipment(eqEnergyUnit) and not HasEquipment(eqNavalEnergyUnit);
    eqNavalEnergyUnit:
      Result := not HasEquipment(eqNavalEnergyUnit);
    eqMissile:
      Result := FPlayer.MissileCount < MAX_MISSILES;
    eqHardenedMissile:
      Result := FPlayer.MissileCount < MAX_MISSILES;
    eqPassengerBerth:
      Result := FPlayer.PassengerBerths < 4;
  else
    Result := not HasEquipment(EqID);
  end;
end;

procedure TEliteUniverse.InstallEquipment(EqID: TEquipmentType);
begin
  case EqID of
    eqFuelScoops: FPlayer.FuelScoops := True;
    eqFuelInjectors: FPlayer.FuelInjectors := True;
    eqECM: FPlayer.ECM := True;
    eqEscapePod: FPlayer.EscapePod := True;
    eqDockingComputer: FPlayer.DockingComputer := True;
    eqCloakingDevice: FPlayer.CloakingDevice := True;
    eqEnergyUnit: FPlayer.EnergyRechargeMultiplier := 1.8;
    eqNavalEnergyUnit: FPlayer.EnergyRechargeMultiplier := 2.6;
    eqShieldBooster: ; // Applied in ship stats calculation
    eqShieldEnhancer: ;
    eqMissile: Inc(FPlayer.MissileCount);
    eqHardenedMissile: begin Inc(FPlayer.MissileCount); Inc(FPlayer.HardenedMissiles); end;
    eqPassengerBerth: Inc(FPlayer.PassengerBerths);
    eqCargoBay: FPlayer.CargoCapacity += 35;
  end;

  if (EqID in [eqLaserPulse, eqLaserBeam, eqLaserMining, eqLaserMilitary]) then
  begin
    if FPlayer.ForwardWeapon = ltNone then
      case EqID of
        eqLaserPulse: FPlayer.ForwardWeapon := ltPulse;
        eqLaserBeam: FPlayer.ForwardWeapon := ltBeam;
        eqLaserMining: FPlayer.ForwardWeapon := ltMining;
        eqLaserMilitary: FPlayer.ForwardWeapon := ltMilitary;
      end
    else if FPlayer.AftWeapon = ltNone then
      case EqID of
        eqLaserPulse: FPlayer.AftWeapon := ltPulse;
        eqLaserBeam: FPlayer.AftWeapon := ltBeam;
        eqLaserMining: FPlayer.AftWeapon := ltMining;
        eqLaserMilitary: FPlayer.AftWeapon := ltMilitary;
      end
    else if FPlayer.PortWeapon = ltNone then
      case EqID of
        eqLaserPulse: FPlayer.PortWeapon := ltPulse;
        eqLaserBeam: FPlayer.PortWeapon := ltBeam;
        eqLaserMining: FPlayer.PortWeapon := ltMining;
        eqLaserMilitary: FPlayer.PortWeapon := ltMilitary;
      end
    else if FPlayer.StarboardWeapon = ltNone then
      case EqID of
        eqLaserPulse: FPlayer.StarboardWeapon := ltPulse;
        eqLaserBeam: FPlayer.StarboardWeapon := ltBeam;
        eqLaserMining: FPlayer.StarboardWeapon := ltMining;
        eqLaserMilitary: FPlayer.StarboardWeapon := ltMilitary;
      end;
  end;
end;

procedure TEliteUniverse.RemoveEquipment(EqID: TEquipmentType);
begin
  case EqID of
    eqFuelScoops: FPlayer.FuelScoops := False;
    eqFuelInjectors: FPlayer.FuelInjectors := False;
    eqECM: FPlayer.ECM := False;
    eqEscapePod: FPlayer.EscapePod := False;
    eqDockingComputer: FPlayer.DockingComputer := False;
    eqCloakingDevice: FPlayer.CloakingDevice := False;
    eqEnergyUnit, eqNavalEnergyUnit: FPlayer.EnergyRechargeMultiplier := 1.0;
    eqMissile: if FPlayer.MissileCount > 0 then Dec(FPlayer.MissileCount);
    eqHardenedMissile: begin
      if FPlayer.HardenedMissiles > 0 then Dec(FPlayer.HardenedMissiles);
      if FPlayer.MissileCount > 0 then Dec(FPlayer.MissileCount);
    end;
    eqPassengerBerth: if FPlayer.PassengerBerths > 0 then Dec(FPlayer.PassengerBerths);
    eqCargoBay: begin
      FPlayer.CargoCapacity -= 35;
      if FPlayer.CargoCapacity < 20 then FPlayer.CargoCapacity := 20;
    end;
  end;

  if EqID in [eqLaserPulse, eqLaserBeam, eqLaserMining, eqLaserMilitary] then
  begin
    if FPlayer.StarboardWeapon <> ltNone then FPlayer.StarboardWeapon := ltNone
    else if FPlayer.PortWeapon <> ltNone then FPlayer.PortWeapon := ltNone
    else if FPlayer.AftWeapon <> ltNone then FPlayer.AftWeapon := ltNone
    else if FPlayer.ForwardWeapon <> ltNone then FPlayer.ForwardWeapon := ltNone;
  end;
end;

function TEliteUniverse.GetEquipmentCount: Integer;
begin
  Result := FPlayer.EquipmentCount;
end;

function TEliteUniverse.GetEquipment(Index: Integer): TEquipmentType;
begin
  if (Index >= 0) and (Index < FPlayer.EquipmentCount) then
    Result := FPlayer.InstalledEquipment[Index]
  else
    Result := eqNone;
end;

// ===== Ship Methods =====

function TEliteUniverse.BuyShip(ShipIndex: Integer): Boolean;
var
  ShipPrice, TradeIn: Integer;
begin
  Result := False;
  if (ShipIndex < 0) or (ShipIndex >= ShipDefCount) then Exit;
  if ShipIndex = FPlayer.ShipIndex then Exit;

  ShipPrice := ShipDefs[ShipIndex].BasePrice;
  TradeIn := GetShipTradeInValue;

  if FPlayer.Cash + TradeIn < ShipPrice then Exit;

  FPlayer.Cash := FPlayer.Cash + TradeIn - ShipPrice;
  FPlayer.ShipIndex := ShipIndex;
  FPlayer.CargoCapacity := ShipDefs[ShipIndex].CargoCapacity;
  FPlayer.PassengerBerths := 0;
  FPlayer.PassengerCount := 0;

  Result := True;
end;

function TEliteUniverse.CanBuyShip(ShipIndex: Integer): Boolean;
var
  ShipPrice, TradeIn: Integer;
begin
  Result := False;
  if (ShipIndex < 0) or (ShipIndex >= ShipDefCount) then Exit;
  if ShipIndex = FPlayer.ShipIndex then Exit;

  ShipPrice := ShipDefs[ShipIndex].BasePrice;
  TradeIn := GetShipTradeInValue;
  Result := FPlayer.Cash + TradeIn >= ShipPrice;
end;

function TEliteUniverse.GetShipTradeInValue: Integer;
var
  ShipDef: TShipDefinition;
  Condition: Single;
begin
  ShipDef := ShipDefs[FPlayer.ShipIndex];
  Condition := 0.75;
  Result := Round(ShipDef.BasePrice * Condition);
end;

function TEliteUniverse.GetPlayerShipDef: TShipDefinition;
begin
  Result := ShipDefs[FPlayer.ShipIndex];
end;

// ===== Passenger Methods =====

function TEliteUniverse.AddPassenger(const AName, ASpecies: string;
  ADestPlanet: Integer; AFee, AAdvance, ARisk: Integer;
  ADeadline: Double): Boolean;
var
  P: TPassengerContract;
begin
  Result := False;
  if FPlayer.PassengerCount >= FPlayer.PassengerBerths then Exit;
  if FPlayer.PassengerCount >= 4 then Exit;

  P.Name := AName;
  P.Species := ASpecies;
  P.StartPlanet := FPlayer.CurrentPlanet;
  P.DestPlanet := ADestPlanet;
  P.Fee := AFee;
  P.Advance := AAdvance;
  P.Risk := ARisk;
  P.Deadline := ADeadline;
  P.Active := True;

  FPlayer.Passengers[FPlayer.PassengerCount] := P;
  Inc(FPlayer.PassengerCount);
  FPlayer.Cash += AAdvance;

  Result := True;
end;

function TEliteUniverse.RemovePassenger(Index: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  if (Index < 0) or (Index >= FPlayer.PassengerCount) then Exit;

  for I := Index to FPlayer.PassengerCount - 2 do
    FPlayer.Passengers[I] := FPlayer.Passengers[I + 1];
  Dec(FPlayer.PassengerCount);
  Result := True;
end;

function TEliteUniverse.GetPassengerCount: Integer;
begin
  Result := FPlayer.PassengerCount;
end;

function TEliteUniverse.GetPassenger(Index: Integer): TPassengerContract;
begin
  if (Index >= 0) and (Index < FPlayer.PassengerCount) then
    Result := FPlayer.Passengers[Index]
  else
    FillChar(Result, SizeOf(Result), 0);
end;

procedure TEliteUniverse.CheckPassengerContracts(CurrentTime: Double);
var
  I: Integer;
  P: TPassengerContract;
  Fee: Integer;
begin
  for I := FPlayer.PassengerCount - 1 downto 0 do
  begin
    P := FPlayer.Passengers[I];
    if not P.Active then
    begin
      RemovePassenger(I);
      Continue;
    end;

    if FPlayer.CurrentPlanet = P.DestPlanet then
    begin
      if CurrentTime <= P.Deadline then
      begin
        Fee := P.Fee;
        if CurrentTime <= P.Deadline - 3600 then
          Fee := Round(Fee * 1.1);
        FPlayer.Cash += Fee;
        AddKill;
      end
      else
      begin
        Fee := P.Fee div 2;
        FPlayer.Cash += Fee;
      end;
      RemovePassenger(I);
    end
    else if CurrentTime > P.Deadline then
    begin
      RemovePassenger(I);
    end;
  end;
end;

function TEliteUniverse.GeneratePassengerContracts(StationTechLevel: Integer; CurrentTime: Double): Integer;
var
  Count, I, Dest, Risk, Fee, Advance: Integer;
  RouteLen: Integer;
  DaysUntilDeparture: Integer;
  Deadline: Double;
  PName: string;
  NumNames: Integer;
  Names: array[0..15] of string;
begin
  NumNames := 16;
  Names[0] := 'Jameson'; Names[1] := 'Ross'; Names[2] := 'Fenric';
  Names[3] := 'Krant'; Names[4] := 'Baron'; Names[5] := 'Stimpson';
  Names[6] := 'Urquhart'; Names[7] := 'Dallin'; Names[8] := 'Morgan';
  Names[9] := 'Cheng'; Names[10] := 'Nexus'; Names[11] := 'Drake';
  Names[12] := 'Volkov'; Names[13] := 'Santos'; Names[14] := 'Yamamoto';
  Names[15] := 'OReilly';

  Count := 2 + (StationTechLevel div 3);
  if Count > 6 then Count := 6;
  Result := 0;

  for I := 0 to Count - 1 do
  begin
    repeat
      Dest := Random(GALAXY_SIZE);
    until (Dest <> FPlayer.CurrentPlanet);

    RouteLen := DistanceBetween(FPlayer.CurrentPlanet, Dest);
    if RouteLen <= 0 then Continue;
    if RouteLen > 800 then Continue;

    Risk := Random(3);
    DaysUntilDeparture := 1 + Random(8);
    Deadline := CurrentTime + DaysUntilDeparture * 86400 + RouteLen * 36;

    Fee := (RouteLen div 10) * 10 + Risk * 200 + Random(200);
    if Fee < 100 then Fee := 100;
    Advance := Fee div 5;

    PName := Names[Random(NumNames)];

    if AddPassenger(PName, 'Human', Dest, Fee, Advance, Risk, Deadline) then
      Inc(Result);
  end;
end;

// ===== Rating Methods =====

function TEliteUniverse.AddKill: Integer;
begin
  Inc(FPlayer.KillCount);
  FPlayer.Rating := RatingFromKills(FPlayer.KillCount);
  Result := FPlayer.KillCount;
end;

function TEliteUniverse.GetKillCount: Integer;
begin
  Result := FPlayer.KillCount;
end;

function TEliteUniverse.GetRating: TShipRating;
begin
  Result := FPlayer.Rating;
end;

function TEliteUniverse.GetRatingName: string;
begin
  Result := uequipment.GetRatingName(FPlayer.Rating);
end;

function TEliteUniverse.UseMissile: Boolean;
begin
  Result := False;
  if FPlayer.MissileCount > 0 then
  begin
    Dec(FPlayer.MissileCount);
    Result := True;
  end;
end;

end.
