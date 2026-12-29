-- Consultas de leitura. Os identificadores correspondem ao bloco Command em Lang/English.xml.
local comandos = {
    [72] = "/status",
    [73] = "/pontos",
    [74] = "/zen",
    [75] = "/resetinfo",
    [76] = "/vip",
    [77] = "/ajuda",
    [78] = "/rates",
    [79] = "/drop",
    [80] = "/chaos",
    [81] = "/eventos",
    [82] = "/boss",
    [83] = "/online",
    [89] = "/gp",
    [90] = "/ranking",
    [91] = "/treino",
    [92] = "/joias",
    [93] = "/banco",
    [94] = "/bau",
    [95] = "/mercado",
    [96] = "/recompensa",
    [97] = "/participar",
    [98] = "/autostat",
    [99] = "/autoreset",
}
-- A projecao do reset e de leitura. A distribuicao de atributos usa o objeto do GS.
-- Projecao gerada a partir de Hard/regras.json
local meta = 1700
local pontosPorReset = 500
local custos = {
    {1, 10, 1000000},
    {11, 20, 5000000},
    {21, 30, 10000000},
    {31, 40, 20000000},
    {41, 50, 40000000},
    {51, 60, 60000000},
    {61, 70, 80000000},
    {71, 80, 100000000},
    {81, 90, 150000000},
    {91, 100, 200000000},
    {101, 110, 250000000},
    {111, 120, 300000000},
    {121, 130, 350000000},
    {131, 140, 400000000},
    {141, 150, 450000000},
    {151, 2147483647, 500000000},
}
local ultimo, distribuindo, ultimaAcao = {}, {}, {}
local pendencias,medidas={},{}
local custoBase, custoPonto = 10000, 10
local valoresGP = {[0]=1,1,4,6}
-- Gerado do Atlas. Cada grupo representa o centro aproximado de uma area.
local treinos = {
    {"Lorencia",1,10000,{
        {"Spider",2,203,167},
        {"Budge Dragon",4,203,167},
        {"Budge Dragon",4,187,54},
        {"Bull Fighter",6,187,54},
        {"Lich",14,135,206},
        {"Skeleton",19,135,206},
        {"Hound",9,51,127},
        {"Elite Bull Fighter",12,51,127},
        {"Giant",17,34,45},
        {"Spider",2,189,118},
        {"Bull Fighter",6,147,81},
    }},
    {"Devias",10,10000,{
        {"Worm",20,207,140},
        {"Hommerd",24,207,140},
        {"Ice Monster",22,108,125},
        {"Hommerd",24,108,125},
        {"Yeti",30,108,125},
        {"Assassin",26,108,125},
        {"Elite Yeti",36,108,125},
        {"Elite Yeti",36,27,102},
        {"Elite Yeti",36,43,214},
        {"Ice Queen",52,43,214},
        {"Worm",20,216,116},
        {"Ice Monster",22,162,24},
    }},
    {"Noria",1,10000,{
        {"Spider",2,193,113},
        {"Goblin",3,131,113},
        {"Goblin",3,191,180},
        {"Goblin",3,191,57},
        {"Chain Scorpion",5,131,113},
        {"Chain Scorpion",5,191,57},
        {"Chain Scorpion",5,191,180},
        {"Elite Goblin",8,176,21},
        {"Elite Goblin",8,93,56},
        {"Beetle Monster",10,176,21},
        {"Beetle Monster",10,93,56},
        {"Hunter",13,176,21},
        {"Hunter",13,93,56},
        {"Forest Monster",15,35,90},
        {"Forest Monster",15,74,144},
        {"Forest Monster",15,176,215},
        {"Agon",16,35,90},
        {"Agon",16,74,144},
        {"Agon",16,176,215},
        {"Stone Golem",18,59,208},
        {"Goblin",3,148,114},
        {"Chain Scorpion",5,137,95},
    }},
    {"Arena",50,10000,{
        {"Ghost",32,67,76},
        {"Ghost",32,68,76},
        {"Yeti",30,66,93},
        {"Elite Yeti",36,67,93},
        {"Elite Yeti",36,57,82},
        {"Skeleton Archer",34,68,74},
        {"Alquamos",75,57,73},
        {"Alquamos",75,56,88},
        {"Ax Warrior",75,57,66},
        {"Queen Rainier",82,59,94},
        {"Queen Rainier",82,57,81},
        {"Iron Rider",82,68,93},
        {"Mega Crust",78,47,85},
        {"Mega Crust",78,47,81},
        {"Lizard Warrior",78,49,95},
        {"Drakan",86,47,88},
        {"Drakan",86,47,77},
        {"Beam Knight",84,83,77},
        {"Chief Skeleton Warrior",95,67,74},
        {"Chief Skeleton Archer",97,68,57},
        {"Hell Hound",38,38,85},
        {"Hell Hound",38,38,92},
        {"Totem Golem",36,31,91},
        {"Hell Spider",40,31,75},
        {"Hell Spider",40,45,95},
        {"Chief Skeleton Warrior",42,38,68},
        {"Phantom Knight",96,29,74},
        {"Phantom Knight",96,30,90},
        {"Sapi-Duo",96,30,76},
        {"Alpha Crust",92,48,59},
        {"Alpha Crust",92,38,86},
        {"Queen Bee",92,46,59},
        {"Great Drakan",100,38,94},
        {"Great Drakan",100,29,91},
        {"Shadow Pawn",98,46,111},
        {"Queen Rainier",82,56,93},
        {"Queen Rainier",82,49,111},
        {"Queen Rainier",82,40,111},
        {"Dark Skull Soldier",100,32,66},
        {"Giant Ogre",107,38,66},
        {"Poison Bull Fighter",46,19,83},
        {"Poison Bull Fighter",46,13,92},
        {"Thunder Lich",44,13,91},
        {"Dark Knight",48,31,111},
        {"Dark Knight",48,29,94},
        {"Shadow",47,29,111},
        {"Death Angel",105,20,77},
        {"Death Angel",105,19,84},
        {"Orcus",105,12,94},
        {"Death Centurion",114,20,70},
        {"Death Centurion",114,12,76},
        {"Rogue Centurion",114,22,111},
        {"Necron",109,20,111},
        {"Necron",109,35,111},
        {"Gollock",108,12,110},
        {"Schriker",119,38,113},
        {"Schriker",119,26,113},
        {"Narcondra",120,47,113},
        {"Red Skeleton Knight",114,10,74},
        {"Magic Skeleton",127,29,75},
        {"Cursed Wizard",54,8,76},
        {"Cursed Wizard",54,12,90},
        {"Poison Shadow",50,14,112},
        {"Death Cow",57,13,66},
        {"Death Cow",57,20,78},
        {"Death Cow",57,11,66},
        {"Aegis",111,20,63},
        {"Aegis",111,10,58},
        {"Crypos",114,11,58},
        {"Death Angel",121,20,71},
        {"Death Angel",121,28,59},
        {"Necron",125,20,56},
        {"Death Centurion",130,14,113},
        {"Death Centurion",130,23,113},
        {"Death Centurion",130,28,66},
        {"Schriker",135,20,64},
        {"Schriker",135,10,56},
        {"Kentauros Warrior",126,32,113},
        {"Chief Skeleton Warrior",110,29,58},
        {"Chief Skeleton Archer",112,29,93},
        {"Devil",60,46,48},
        {"Devil",60,38,50},
        {"Devil",60,59,56},
        {"Death Knight",62,57,59},
        {"Death Knight",62,53,48},
        {"Death Gorgon",64,48,55},
        {"Splinter Wolf",80,46,41},
        {"Splinter Wolf",80,47,39},
        {"Splinter Wolf",80,32,48},
        {"Satyros",85,56,50},
        {"Satyros",85,65,51},
        {"Zombie Fighter",90,46,39},
        {"Blade Hunter",88,38,44},
        {"Blade Hunter",88,47,48},
        {"Blade Hunter",88,62,57},
        {"Kentauros",93,46,56},
        {"Kentauros",93,56,62},
        {"Witch Queen",94,63,41},
        {"Dark Skull Soldier",118,31,40},
        {"Giant Ogre",120,32,54},
        {"Great Bahamut",66,19,49},
        {"Great Bahamut",66,20,57},
        {"Great Bahamut",66,28,48},
        {"Silver Valkyrie",68,46,84},
        {"Silver Valkyrie",68,46,79},
        {"Silver Valkyrie",68,57,72},
        {"Gigantis",98,13,48},
        {"Gigantis",98,20,48},
        {"Thunder Napin",97,20,42},
        {"Genocider",105,28,41},
        {"Genocider",105,12,56},
        {"Burning Lava Giant",111,12,41},
        {"Persona",118,11,48},
        {"Persona",118,20,36},
        {"Persona",118,30,73},
        {"Dreadfear",119,46,57},
        {"Dreadfear",119,48,41},
        {"Blood Soldier",117,20,43},
        {"Red Skeleton Knight",127,11,40},
        {"Magic Skeleton",135,38,33},
        {"Lizard King",70,12,36},
        {"Lizard King",70,11,73},
        {"Lizard King",70,10,30},
        {"Mutant",72,38,51},
        {"Mutant",72,19,30},
        {"Death Tree",72,31,36},
        {"Sapi-Unus",95,12,29},
        {"Sapi-Unus",95,18,29},
        {"Sapi-Unus",95,26,30},
        {"Shadow Look",104,32,29},
        {"Shadow Look",104,27,29},
        {"Ice Walker",102,11,27},
        {"Blaze Napin",107,12,91},
        {"Blaze Napin",107,10,38},
        {"Ghost Napin",106,11,55},
        {"Sapi Queen",131,41,111},
        {"Sapi Queen",131,18,28},
        {"Berserker Warrior",123,36,27},
        {"Chief Skeleton Warrior",114,27,27},
        {"Chief Skeleton Archer",117,44,30},
        {"Bloody wolf",76,69,56},
        {"Bloody wolf",76,81,65},
        {"Death Rider",78,76,56},
        {"Iron Wheel",80,82,57},
        {"Iron Wheel",80,83,73},
        {"Iron Wheel",80,91,56},
        {"Giant Mammoth",112,81,46},
        {"Giant Mammoth",112,65,35},
        {"Crypta",111,59,34},
        {"Ice Giant",122,88,67},
        {"Ice Giant",122,83,87},
        {"Ice Giant",122,83,78},
        {"Coolutin",132,84,90},
        {"Coolutin",132,64,93},
        {"Coolutin",132,93,79},
        {"Iron Knight",142,95,56},
        {"Iron Knight",142,93,70},
        {"Iron Knight",142,82,39},
        {"Dark Skull Soldier",125,58,32},
        {"Giant Ogre",129,66,29},
        {"Tantalos",83,50,29},
        {"Tantalos",83,52,27},
        {"Tantalos",83,43,27},
        {"Blue Golem",84,59,25},
        {"Blue Golem",84,58,27},
        {"Poison Golem",84,56,44},
        {"Bloody Orc",114,45,11},
        {"Bloody Orc",114,45,27},
        {"Bloody Orc",114,57,14},
        {"Bloody Death Rider",115,55,28},
        {"Bloody Death Rider",115,46,11},
        {"Bloody Death Rider",115,64,14},
        {"Bloody Golem",117,46,38},
        {"Bloody Golem",117,38,14},
        {"Bloody Golem",117,64,31},
        {"Bloody Witch Queen",120,53,6},
        {"Bloody Witch Queen",120,62,8},
        {"Bloody Witch Queen",120,40,27},
        {"Red Skeleton Knight",132,23,13},
        {"Magic Skeleton",140,58,14},
        {"Drakan",86,21,13},
        {"Drakan",86,27,8},
        {"Drakan",86,18,11},
        {"Alpha Crust",92,30,7},
        {"Alpha Crust",92,12,10},
        {"Alpha Crust",92,46,6},
        {"Blood Soldier",117,11,9},
        {"Blood Soldier",117,5,10},
        {"Blood Soldier",117,25,7},
        {"Necron",125,34,7},
        {"Necron",125,33,27},
        {"Necron",125,51,5},
        {"Balram",134,23,27},
        {"Balram",134,11,7},
        {"Balram",134,13,27},
        {"Soram",134,29,38},
        {"Soram",134,60,6},
        {"Soram",134,50,27},
        {"Chief Skeleton Warrior",105,18,7},
        {"Chief Skeleton Archer",106,67,6},
        {"Berserker",100,31,59},
        {"Berserker",100,20,36},
        {"Shadow Knight",100,4,10},
        {"Fire Golem",102,14,66},
        {"Fire Golem",102,47,38},
        {"Fire Golem",102,47,56},
        {"Sapi Queen",131,12,27},
        {"Sapi Queen",131,22,6},
        {"Sapi Queen",131,22,27},
        {"Ice Napin",135,35,9},
        {"Ice Napin",135,43,27},
        {"Ice Napin",135,32,27},
        {"Dark Iron Knight",148,10,38},
        {"Dark Iron Knight",148,46,86},
        {"Dark Iron Knight",148,46,80},
        {"Shadow Master",137,49,112},
        {"Shadow Master",137,61,31},
        {"Genocider Warrior",129,57,87},
        {"Dark Skull Soldier",110,12,7},
        {"Giant Ogre",112,45,10},
        {"Sapi-Tres",102,22,13},
        {"Sapi-Tres",102,19,50},
        {"Bone Scorpion",103,61,6},
        {"Twin Tale",117,66,50},
        {"Twin Tale",117,69,8},
        {"Condra",117,65,39},
        {"Dark Mammoth",140,10,7},
        {"Dark Mammoth",140,36,9},
        {"Ice Napin",135,74,7},
        {"Dark Giant",143,82,28},
        {"Dark Giant",143,52,27},
        {"Dark Giant",143,82,13},
        {"Dark Coolutin",145,60,56},
        {"Dark Coolutin",145,29,56},
        {"Dark Coolutin",145,75,18},
        {"Dark Iron Knight",148,82,30},
        {"Dark Iron Knight",148,30,37},
        {"Dark Iron Knight",148,64,14},
        {"Red Skeleton Knight",119,14,27},
        {"Magic Skeleton",125,83,27},
        {"Blood Soldier",117,79,11},
        {"Blood Soldier",117,80,11},
        {"Blood Soldier",117,75,7},
        {"Necron",125,89,10},
        {"Necron",125,92,11},
        {"Necron",125,92,18},
        {"Balram",134,93,6},
        {"Balram",134,93,18},
        {"Balram",134,88,22},
        {"Soram",134,96,10},
        {"Soram",134,96,19},
        {"Soram",134,95,27},
        {"Sapi Queen",131,82,27},
        {"Sapi Queen",131,82,32},
        {"Sapi Queen",131,84,28},
        {"Ice Napin",135,92,32},
        {"Ice Napin",135,83,38},
        {"Ice Napin",135,83,20},
        {"Dark Iron Knight",148,94,35},
        {"Dark Iron Knight",148,92,35},
        {"Dark Iron Knight",148,94,27},
        {"Schriker",135,95,41},
        {"Schriker",135,95,44},
        {"Schriker",135,82,37},
        {"Ferea Knight",121,83,46},
        {"Ferea Knight",121,81,52},
        {"Ferea Fighter",123,85,44},
        {"Ferea Archer",122,90,47},
        {"Ferea Archer",122,88,56},
        {"Ferea Archer",122,97,51},
        {"Deep Dungeon Skeleton Warrior",170,97,58},
        {"Deep Dungeon Skeleton Warrior",170,85,37},
        {"Deep Dungeon Larva",170,81,59},
        {"Deep Dungeon Elite Skeleton War",250,88,62},
        {"Deep Dungeon Elite Skeleton War",250,96,37},
        {"Deep Dungeon Hell Spider",250,95,66},
        {"Deep Dungeon Thunder Lich",275,83,70},
        {"Deep Dungeon Thunder Lich",275,84,70},
        {"Deep Dungeon Poison Bull Fighte",275,75,56},
        {"Deep Dungeon Dark Knight",275,88,70},
        {"Deep Dungeon Dark Knight",275,94,74},
        {"Deep Dungeon Dark Knight",275,83,67},
        {"Swarmface",275,97,65},
        {"Swarmface",275,93,74},
        {"Wooden Beast",275,96,71},
        {"Mutton Tile",275,95,79},
        {"Mutton Tile",275,84,80},
        {"Swamp Wizard",275,95,83},
        {"Bahamut of Abyss",410,83,82},
        {"Bahamut of Abyss",410,83,85},
        {"Vepar of Abyss",410,83,90},
        {"Silver Valkyrie of Abyss",430,93,87},
        {"Silver Valkyrie of Abyss",430,85,92},
        {"Medium Bahamut of Abyss",430,85,80},
        {"Great Bahamut of Abyss",445,95,90},
        {"Great Bahamut of Abyss",445,93,90},
        {"Great Bahamut of Abyss",445,95,97},
        {"Lizard King of Abyss",460,95,99},
        {"Lizard King of Abyss",460,94,81},
        {"Scorched Assasin",470,83,95},
        {"Red Alcamos",490,82,102},
        {"Red Alcamos",490,82,100},
        {"Red Alcamos",490,83,105},
        {"Red Megacrust",495,92,105},
        {"Red Megacrust",495,93,107},
        {"Red Megacrust",495,83,110},
        {"Red Alpha Crust",495,94,107},
        {"Red Alpha Crust",495,85,97},
        {"Red Alpha Crust",495,93,97},
        {"Red Phantom Knight",500,94,109},
        {"Red Phantom Knight",500,84,107},
        {"Red Phantom Knight",500,96,91},
        {"Red Queen Raynor",490,75,112},
        {"Red Queen Raynor",490,82,113},
        {"Red Queen Raynor",490,75,113},
        {"Elite Great Drakan",510,91,114},
        {"Elite Great Drakan",510,97,114},
        {"Elite Great Drakan",510,95,104},
        {"Elite Phoenix of Darkness",515,85,104},
        {"Elite Phoenix of Darkness",515,90,113},
        {"Elite Phoenix of Darkness",515,85,94},
        {"Great Drakan",100,35,8},
        {"Great Drakan",100,35,7},
        {"Venomous Chain Scorpion",99,38,9},
        {"Schriker",135,75,18},
        {"Schriker",135,75,19},
        {"Gigantis Warrior",128,66,29},
    }},
    {"Tarkan",130,10000,{
        {"Death Beam Knight",93,99,142},
    }},
    {"KanturuRuins1",160,50000,{
        {"Kentauros Warrior",126,70,167},
    }},
    {"Elbeland",1,10000,{
        {"Spider",2,34,146},
        {"Spider",2,122,216},
        {"Strange Rabbit",4,71,155},
        {"Strange Rabbit",4,113,195},
        {"Polluted Butterfly",13,106,130},
        {"Polluted Butterfly",13,141,151},
        {"Hideous Rabbit",19,139,114},
        {"Spider",2,51,157},
        {"Strange Rabbit",4,107,210},
    }},
    {"Deep Dungeon 1",770,250000,{
        {"Deep Dungeon Skeleton Warrior",170,50,164},
        {"Deep Dungeon Skeleton Warrior",170,173,163},
        {"Deep Dungeon Skeleton Warrior",170,171,177},
        {"Deep Dungeon Skeleton Warrior",170,109,245},
        {"Deep Dungeon Skeleton Warrior",170,98,170},
        {"Deep Dungeon Skeleton Warrior",170,127,244},
        {"Deep Dungeon Skeleton Warrior",170,152,168},
        {"Deep Dungeon Skeleton Warrior",170,211,142},
        {"Deep Dungeon Skeleton Warrior",170,208,181},
        {"Deep Dungeon Skeleton Warrior",170,103,201},
        {"Deep Dungeon Skeleton Warrior",170,58,131},
        {"Deep Dungeon Skeleton Warrior",170,151,179},
        {"Deep Dungeon Skeleton Warrior",170,112,155},
        {"Deep Dungeon Skeleton Warrior",170,214,214},
        {"Deep Dungeon Skeleton Warrior",170,28,136},
        {"Deep Dungeon Skeleton Warrior",170,5,146},
        {"Deep Dungeon Skeleton Warrior",170,20,215},
        {"Deep Dungeon Skeleton Warrior",170,125,170},
        {"Deep Dungeon Skeleton Warrior",170,158,208},
        {"Deep Dungeon Skeleton Warrior",170,236,200},
        {"Deep Dungeon Skeleton Warrior",170,162,131},
        {"Deep Dungeon Skeleton Warrior",170,20,231},
        {"Deep Dungeon Skeleton Warrior",170,140,244},
        {"Deep Dungeon Skeleton Warrior",170,149,188},
        {"Deep Dungeon Skeleton Warrior",170,186,238},
        {"Deep Dungeon Skeleton Warrior",170,186,129},
        {"Deep Dungeon Skeleton Warrior",170,10,186},
        {"Deep Dungeon Skeleton Warrior",170,80,220},
        {"Deep Dungeon Skeleton Warrior",170,147,227},
        {"Deep Dungeon Skeleton Warrior",170,117,238},
        {"Deep Dungeon Skeleton Warrior",170,224,233},
        {"Deep Dungeon Skeleton Warrior",170,34,238},
        {"Deep Dungeon Skeleton Warrior",170,160,227},
        {"Deep Dungeon Skeleton Warrior",170,176,145},
        {"Deep Dungeon Skeleton Warrior",170,42,186},
        {"Deep Dungeon Skeleton Warrior",170,240,227},
        {"Deep Dungeon Skeleton Warrior",170,236,166},
        {"Deep Dungeon Skeleton Warrior",170,190,177},
        {"Deep Dungeon Skeleton Warrior",170,39,157},
        {"Deep Dungeon Skeleton Warrior",170,69,240},
        {"Deep Dungeon Skeleton Warrior",170,117,220},
        {"Deep Dungeon Skeleton Warrior",170,138,222},
        {"Deep Dungeon Skeleton Warrior",170,192,194},
        {"Deep Dungeon Cyclops",170,13,158},
        {"Deep Dungeon Cyclops",170,23,181},
        {"Deep Dungeon Cyclops",170,88,185},
        {"Deep Dungeon Cyclops",170,58,230},
        {"Deep Dungeon Cyclops",170,95,241},
        {"Deep Dungeon Cyclops",170,165,196},
        {"Deep Dungeon Cyclops",170,212,233},
        {"Deep Dungeon Cyclops",170,237,239},
        {"Deep Dungeon Cyclops",170,61,148},
        {"Deep Dungeon Cyclops",170,57,216},
        {"Deep Dungeon Cyclops",170,199,155},
        {"Deep Dungeon Cyclops",170,160,241},
        {"Deep Dungeon Cyclops",170,87,150},
        {"Deep Dungeon Cyclops",170,51,187},
        {"Deep Dungeon Cyclops",170,35,222},
        {"Deep Dungeon Cyclops",170,182,211},
        {"Deep Dungeon Cyclops",170,52,139},
        {"Deep Dungeon Cyclops",170,79,211},
        {"Deep Dungeon Cyclops",170,237,180},
        {"Deep Dungeon Cyclops",170,245,146},
        {"Deep Dungeon Cyclops",170,98,130},
        {"Deep Dungeon Cyclops",170,124,189},
        {"Deep Dungeon Cyclops",170,230,142},
        {"Deep Dungeon Cyclops",170,208,129},
        {"Deep Dungeon Cyclops",170,75,152},
        {"Deep Dungeon Cyclops",170,69,191},
        {"Deep Dungeon Cyclops",170,42,214},
        {"Deep Dungeon Cyclops",170,240,213},
    }},
    {"Deep Dungeon 2",770,250000,{
        {"Deep Dungeon Chief Skeleton Arc",230,9,37},
        {"Deep Dungeon Chief Skeleton Arc",230,10,21},
        {"Deep Dungeon Chief Skeleton Arc",230,62,84},
        {"Deep Dungeon Chief Skeleton Arc",230,80,102},
        {"Deep Dungeon Chief Skeleton Arc",230,73,28},
        {"Deep Dungeon Chief Skeleton Arc",230,102,40},
        {"Deep Dungeon Chief Skeleton Arc",230,47,38},
        {"Deep Dungeon Chief Skeleton Arc",230,161,111},
        {"Deep Dungeon Chief Skeleton Arc",230,167,52},
        {"Deep Dungeon Chief Skeleton Arc",230,223,38},
        {"Deep Dungeon Chief Skeleton Arc",230,107,25},
        {"Deep Dungeon Chief Skeleton Arc",230,167,24},
        {"Deep Dungeon Chief Skeleton Arc",230,118,97},
        {"Deep Dungeon Chief Skeleton Arc",230,199,53},
        {"Deep Dungeon Chief Skeleton Arc",230,235,8},
        {"Deep Dungeon Chief Skeleton Arc",230,137,8},
        {"Deep Dungeon Chief Skeleton Arc",230,116,61},
        {"Deep Dungeon Chief Skeleton Arc",230,93,21},
        {"Deep Dungeon Chief Skeleton Arc",230,33,120},
        {"Deep Dungeon Chief Skeleton Arc",230,166,6},
        {"Deep Dungeon Chief Skeleton Arc",230,97,78},
        {"Deep Dungeon Chief Skeleton Arc",230,178,110},
        {"Deep Dungeon Chief Skeleton Arc",230,20,73},
        {"Deep Dungeon Chief Skeleton Arc",230,198,87},
        {"Deep Dungeon Chief Skeleton Arc",230,9,5},
        {"Deep Dungeon Chief Skeleton Arc",230,245,79},
        {"Deep Dungeon Chief Skeleton Arc",230,224,70},
        {"Deep Dungeon Chief Skeleton Arc",230,91,116},
        {"Deep Dungeon Chief Skeleton Arc",230,40,82},
        {"Deep Dungeon Chief Skeleton Arc",230,141,55},
        {"Deep Dungeon Chief Skeleton Arc",230,52,73},
        {"Deep Dungeon Cyclops",170,15,107},
        {"Deep Dungeon Cyclops",170,140,105},
        {"Deep Dungeon Cyclops",170,243,117},
        {"Deep Dungeon Cyclops",170,242,94},
        {"Deep Dungeon Cyclops",170,55,14},
        {"Deep Dungeon Cyclops",170,218,16},
        {"Deep Dungeon Cyclops",170,85,8},
        {"Deep Dungeon Cyclops",170,122,6},
        {"Deep Dungeon Cyclops",170,29,27},
        {"Deep Dungeon Cyclops",170,186,86},
        {"Deep Dungeon Cyclops",170,49,50},
        {"Deep Dungeon Cyclops",170,12,53},
        {"Deep Dungeon Cyclops",170,71,61},
        {"Deep Dungeon Cyclops",170,166,62},
        {"Deep Dungeon Cyclops",170,236,32},
        {"Deep Dungeon Cyclops",170,136,18},
        {"Deep Dungeon Cyclops",170,122,26},
        {"Deep Dungeon Cyclops",170,172,97},
        {"Deep Dungeon Cyclops",170,245,35},
        {"Deep Dungeon Cyclops",170,136,42},
        {"Deep Dungeon Cyclops",170,202,22},
        {"Deep Dungeon Cyclops",170,214,91},
        {"Deep Dungeon Cyclops",170,167,75},
        {"Deep Dungeon Cyclops",170,53,126},
        {"Deep Dungeon Cyclops",170,39,6},
        {"Deep Dungeon Cyclops",170,179,14},
        {"Deep Dungeon Cyclops",170,202,117},
        {"Deep Dungeon Cyclops",170,242,66},
        {"Deep Dungeon Cyclops",170,117,71},
        {"Deep Dungeon Cyclops",170,221,119},
        {"Deep Dungeon Cyclops",170,19,85},
    }},
    {"Deep Dungeon 3",770,250000,{
        {"Deep Dungeon Chief Skeleton Arc",230,64,53},
        {"Deep Dungeon Chief Skeleton Arc",230,13,50},
        {"Deep Dungeon Chief Skeleton Arc",230,50,128},
        {"Deep Dungeon Chief Skeleton Arc",230,88,174},
        {"Deep Dungeon Chief Skeleton Arc",230,47,242},
        {"Deep Dungeon Chief Skeleton Arc",230,103,237},
        {"Deep Dungeon Chief Skeleton Arc",230,176,217},
        {"Deep Dungeon Chief Skeleton Arc",230,121,217},
        {"Deep Dungeon Chief Skeleton Arc",230,50,105},
        {"Deep Dungeon Chief Skeleton Arc",230,6,101},
        {"Deep Dungeon Chief Skeleton Arc",230,11,188},
        {"Deep Dungeon Chief Skeleton Arc",230,44,206},
        {"Deep Dungeon Chief Skeleton Arc",230,11,212},
        {"Deep Dungeon Chief Skeleton Arc",230,90,245},
        {"Deep Dungeon Chief Skeleton Arc",230,177,200},
        {"Deep Dungeon Chief Skeleton Arc",230,166,241},
        {"Deep Dungeon Chief Skeleton Arc",230,134,228},
        {"Deep Dungeon Chief Skeleton Arc",230,34,105},
        {"Deep Dungeon Chief Skeleton Arc",230,83,101},
        {"Deep Dungeon Chief Skeleton Arc",230,75,149},
        {"Deep Dungeon Chief Skeleton Arc",230,62,175},
        {"Deep Dungeon Chief Skeleton Arc",230,28,228},
        {"Deep Dungeon Chief Skeleton Arc",230,60,199},
        {"Deep Dungeon Chief Skeleton Arc",230,140,157},
        {"Deep Dungeon Chief Skeleton Arc",230,159,229},
        {"Deep Dungeon Chief Skeleton Arc",230,177,179},
        {"Deep Dungeon Chief Skeleton Arc",230,152,200},
        {"Deep Dungeon Chief Skeleton Arc",230,105,114},
        {"Deep Dungeon Chief Skeleton Arc",230,66,108},
        {"Deep Dungeon Chief Skeleton Arc",230,20,193},
        {"Deep Dungeon Chief Skeleton Arc",230,64,186},
        {"Deep Dungeon Chief Skeleton Arc",230,60,224},
        {"Deep Dungeon Chief Skeleton Arc",230,113,194},
        {"Deep Dungeon Chief Skeleton Arc",230,164,204},
        {"Deep Dungeon Chief Skeleton Arc",230,168,177},
        {"Deep Dungeon Chief Skeleton Arc",230,49,29},
        {"Deep Dungeon Hell Hound",200,46,64},
        {"Deep Dungeon Hell Hound",200,41,51},
        {"Deep Dungeon Hell Hound",200,37,118},
        {"Deep Dungeon Hell Hound",200,74,72},
        {"Deep Dungeon Hell Hound",200,84,119},
        {"Deep Dungeon Hell Hound",200,11,163},
        {"Deep Dungeon Hell Hound",200,7,140},
        {"Deep Dungeon Hell Hound",200,7,113},
        {"Deep Dungeon Hell Hound",200,92,187},
        {"Deep Dungeon Hell Hound",200,113,171},
        {"Deep Dungeon Hell Hound",200,203,183},
        {"Deep Dungeon Hell Hound",200,206,218},
        {"Deep Dungeon Hell Hound",200,55,78},
        {"Deep Dungeon Hell Hound",200,24,101},
        {"Deep Dungeon Hell Hound",200,40,88},
        {"Deep Dungeon Hell Hound",200,66,95},
        {"Deep Dungeon Hell Hound",200,90,154},
        {"Deep Dungeon Hell Hound",200,76,187},
        {"Deep Dungeon Hell Hound",200,81,131},
        {"Deep Dungeon Hell Hound",200,29,199},
        {"Deep Dungeon Hell Hound",200,125,160},
        {"Deep Dungeon Hell Hound",200,134,173},
        {"Deep Dungeon Hell Hound",200,186,228},
        {"Deep Dungeon Hell Hound",200,33,28},
        {"Deep Dungeon Hell Hound",200,14,89},
        {"Deep Dungeon Hell Hound",200,49,190},
        {"Deep Dungeon Hell Hound",200,102,179},
        {"Deep Dungeon Hell Hound",200,95,141},
        {"Deep Dungeon Hell Hound",200,102,165},
        {"Deep Dungeon Hell Hound",200,70,245},
        {"Deep Dungeon Hell Hound",200,102,223},
        {"Deep Dungeon Hell Hound",200,51,52},
        {"Deep Dungeon Hell Hound",200,24,34},
        {"Deep Dungeon Hell Hound",200,65,73},
        {"Deep Dungeon Hell Hound",200,18,175},
        {"Deep Dungeon Hell Hound",200,44,155},
        {"Deep Dungeon Hell Hound",200,66,152},
        {"Deep Dungeon Hell Hound",200,35,178},
        {"Deep Dungeon Hell Hound",200,43,207},
        {"Deep Dungeon Hell Hound",200,77,215},
        {"Deep Dungeon Hell Hound",200,163,159},
        {"Deep Dungeon Hell Hound",200,186,170},
    }},
    {"Deep Dungeon 4",770,250000,{
        {"Deep Dungeon Elite Skeleton War",250,18,7},
        {"Deep Dungeon Elite Skeleton War",250,141,6},
        {"Deep Dungeon Elite Skeleton War",250,204,31},
        {"Deep Dungeon Elite Skeleton War",250,162,140},
        {"Deep Dungeon Elite Skeleton War",250,184,153},
        {"Deep Dungeon Elite Skeleton War",250,100,25},
        {"Deep Dungeon Elite Skeleton War",250,184,61},
        {"Deep Dungeon Elite Skeleton War",250,224,44},
        {"Deep Dungeon Elite Skeleton War",250,243,156},
        {"Deep Dungeon Elite Skeleton War",250,245,238},
        {"Deep Dungeon Elite Skeleton War",250,113,4},
        {"Deep Dungeon Elite Skeleton War",250,202,7},
        {"Deep Dungeon Elite Skeleton War",250,201,122},
        {"Deep Dungeon Elite Skeleton War",250,232,139},
        {"Deep Dungeon Elite Skeleton War",250,67,40},
        {"Deep Dungeon Elite Skeleton War",250,164,17},
        {"Deep Dungeon Elite Skeleton War",250,215,20},
        {"Deep Dungeon Elite Skeleton War",250,222,122},
        {"Deep Dungeon Elite Skeleton War",250,150,34},
        {"Deep Dungeon Elite Skeleton War",250,126,62},
        {"Deep Dungeon Elite Skeleton War",250,194,56},
        {"Deep Dungeon Elite Skeleton War",250,209,146},
        {"Deep Dungeon Elite Skeleton War",250,117,92},
        {"Deep Dungeon Elite Skeleton War",250,147,57},
        {"Deep Dungeon Elite Skeleton War",250,233,20},
        {"Deep Dungeon Elite Skeleton War",250,211,124},
        {"Deep Dungeon Elite Skeleton War",250,224,234},
        {"Deep Dungeon Elite Skeleton War",250,117,14},
        {"Deep Dungeon Elite Skeleton War",250,167,95},
        {"Deep Dungeon Elite Skeleton War",250,220,191},
        {"Deep Dungeon Elite Skeleton War",250,25,15},
        {"Deep Dungeon Thunder Lich",275,92,34},
        {"Deep Dungeon Thunder Lich",275,180,16},
        {"Deep Dungeon Thunder Lich",275,183,95},
        {"Deep Dungeon Thunder Lich",275,181,118},
        {"Deep Dungeon Thunder Lich",275,183,134},
        {"Deep Dungeon Thunder Lich",275,118,36},
        {"Deep Dungeon Thunder Lich",275,178,36},
        {"Deep Dungeon Thunder Lich",275,163,65},
        {"Deep Dungeon Thunder Lich",275,246,75},
        {"Deep Dungeon Thunder Lich",275,237,95},
        {"Deep Dungeon Thunder Lich",275,98,79},
        {"Deep Dungeon Thunder Lich",275,109,66},
        {"Deep Dungeon Thunder Lich",275,245,45},
        {"Deep Dungeon Thunder Lich",275,208,160},
        {"Deep Dungeon Thunder Lich",275,123,79},
        {"Deep Dungeon Thunder Lich",275,83,4},
        {"Deep Dungeon Thunder Lich",275,213,246},
        {"Deep Dungeon Thunder Lich",275,86,51},
        {"Deep Dungeon Thunder Lich",275,77,38},
        {"Deep Dungeon Thunder Lich",275,151,34},
        {"Deep Dungeon Thunder Lich",275,205,67},
        {"Deep Dungeon Thunder Lich",275,54,9},
        {"Deep Dungeon Thunder Lich",275,234,20},
        {"Deep Dungeon Thunder Lich",275,240,186},
        {"Deep Dungeon Thunder Lich",275,98,66},
        {"Deep Dungeon Thunder Lich",275,211,84},
        {"Deep Dungeon Thunder Lich",275,234,212},
    }},
    {"Deep Dungeon 5",770,250000,{
        {"Deep Dungeon Skeleton Warrior",170,40,198},
        {"Deep Dungeon Skeleton Warrior",170,42,210},
        {"Deep Dungeon Skeleton Warrior",170,21,232},
        {"Deep Dungeon Skeleton Warrior",170,36,122},
        {"Deep Dungeon Skeleton Warrior",170,29,198},
        {"Deep Dungeon Thunder Lich",275,8,243},
        {"Deep Dungeon Thunder Lich",275,53,115},
        {"Deep Dungeon Thunder Lich",275,136,197},
        {"Deep Dungeon Thunder Lich",275,138,233},
        {"Deep Dungeon Thunder Lich",275,115,248},
        {"Deep Dungeon Thunder Lich",275,241,222},
        {"Deep Dungeon Thunder Lich",275,57,49},
        {"Deep Dungeon Thunder Lich",275,67,80},
        {"Deep Dungeon Thunder Lich",275,78,96},
        {"Deep Dungeon Thunder Lich",275,41,223},
        {"Deep Dungeon Thunder Lich",275,20,243},
        {"Deep Dungeon Thunder Lich",275,124,168},
        {"Deep Dungeon Thunder Lich",275,202,237},
        {"Deep Dungeon Thunder Lich",275,178,227},
        {"Deep Dungeon Thunder Lich",275,11,89},
        {"Deep Dungeon Thunder Lich",275,33,63},
        {"Deep Dungeon Thunder Lich",275,114,82},
        {"Deep Dungeon Thunder Lich",275,106,107},
        {"Deep Dungeon Thunder Lich",275,52,203},
        {"Deep Dungeon Thunder Lich",275,36,243},
        {"Deep Dungeon Thunder Lich",275,88,185},
        {"Deep Dungeon Thunder Lich",275,34,136},
        {"Deep Dungeon Thunder Lich",275,106,123},
        {"Deep Dungeon Thunder Lich",275,130,156},
        {"Deep Dungeon Thunder Lich",275,184,156},
        {"Deep Dungeon Thunder Lich",275,33,41},
        {"Deep Dungeon Thunder Lich",275,38,92},
        {"Deep Dungeon Thunder Lich",275,110,65},
        {"Deep Dungeon Thunder Lich",275,55,222},
        {"Deep Dungeon Thunder Lich",275,7,214},
        {"Deep Dungeon Thunder Lich",275,100,134},
        {"Deep Dungeon Thunder Lich",275,144,195},
        {"Deep Dungeon Thunder Lich",275,83,231},
        {"Deep Dungeon Thunder Lich",275,100,248},
        {"Deep Dungeon Thunder Lich",275,54,243},
        {"Deep Dungeon Thunder Lich",275,98,189},
        {"Deep Dungeon Thunder Lich",275,131,182},
        {"Deep Dungeon Thunder Lich",275,132,145},
        {"Deep Dungeon Thunder Lich",275,108,234},
        {"Deep Dungeon Thunder Lich",275,137,93},
        {"Deep Dungeon Thunder Lich",275,180,69},
        {"Deep Dungeon Thunder Lich",275,138,11},
        {"Deep Dungeon Thunder Lich",275,158,47},
        {"Deep Dungeon Thunder Lich",275,144,47},
        {"Deep Dungeon Thunder Lich",275,138,68},
        {"Deep Dungeon Thunder Lich",275,128,59},
        {"Deep Dungeon Thunder Lich",275,167,69},
        {"Deep Dungeon Thunder Lich",275,153,95},
        {"Deep Dungeon Thunder Lich",275,160,101},
        {"Deep Dungeon Thunder Lich",275,148,104},
        {"Deep Dungeon Thunder Lich",275,241,18},
        {"Deep Dungeon Thunder Lich",275,209,20},
        {"Deep Dungeon Thunder Lich",275,241,184},
        {"Deep Dungeon Thunder Lich",275,219,151},
        {"Deep Dungeon Thunder Lich",275,215,131},
        {"Deep Dungeon Thunder Lich",275,186,139},
        {"Deep Dungeon Thunder Lich",275,165,124},
        {"Deep Dungeon Thunder Lich",275,227,103},
        {"Deep Dungeon Thunder Lich",275,220,68},
        {"Deep Dungeon Thunder Lich",275,204,98},
        {"Deep Dungeon Thunder Lich",275,235,127},
        {"Deep Dungeon Thunder Lich",275,239,162},
        {"Deep Dungeon Thunder Lich",275,228,88},
        {"Deep Dungeon Thunder Lich",275,245,104},
        {"Deep Dungeon Thunder Lich",275,204,80},
        {"Deep Dungeon Thunder Lich",275,180,91},
        {"Deep Dungeon Poison Bull Fighte",275,8,171},
        {"Deep Dungeon Poison Bull Fighte",275,81,242},
        {"Deep Dungeon Poison Bull Fighte",275,38,152},
        {"Deep Dungeon Poison Bull Fighte",275,37,173},
        {"Deep Dungeon Poison Bull Fighte",275,228,239},
        {"Deep Dungeon Poison Bull Fighte",275,97,122},
        {"Deep Dungeon Poison Bull Fighte",275,97,134},
        {"Deep Dungeon Poison Bull Fighte",275,54,130},
        {"Deep Dungeon Poison Bull Fighte",275,126,214},
        {"Deep Dungeon Poison Bull Fighte",275,223,19},
        {"Deep Dungeon Poison Bull Fighte",275,238,41},
        {"Deep Dungeon Poison Bull Fighte",275,170,53},
        {"Deep Dungeon Poison Bull Fighte",275,142,35},
        {"Deep Dungeon Dark Knight",275,29,33},
        {"Deep Dungeon Dark Knight",275,7,58},
        {"Deep Dungeon Dark Knight",275,69,155},
        {"Deep Dungeon Dark Knight",275,48,123},
        {"Deep Dungeon Dark Knight",275,160,242},
        {"Deep Dungeon Dark Knight",275,183,240},
        {"Deep Dungeon Dark Knight",275,10,81},
        {"Deep Dungeon Dark Knight",275,91,38},
        {"Deep Dungeon Dark Knight",275,68,199},
        {"Deep Dungeon Dark Knight",275,92,153},
        {"Deep Dungeon Dark Knight",275,195,210},
        {"Deep Dungeon Dark Knight",275,127,198},
        {"Deep Dungeon Dark Knight",275,182,189},
        {"Deep Dungeon Dark Knight",275,158,175},
        {"Deep Dungeon Dark Knight",275,229,223},
        {"Deep Dungeon Dark Knight",275,241,240},
        {"Deep Dungeon Dark Knight",275,101,82},
        {"Deep Dungeon Dark Knight",275,65,64},
        {"Deep Dungeon Dark Knight",275,26,162},
        {"Deep Dungeon Dark Knight",275,18,195},
        {"Deep Dungeon Dark Knight",275,200,175},
        {"Deep Dungeon Dark Knight",275,166,192},
        {"Deep Dungeon Dark Knight",275,37,11},
        {"Deep Dungeon Dark Knight",275,84,14},
        {"Deep Dungeon Dark Knight",275,53,13},
        {"Deep Dungeon Dark Knight",275,70,11},
        {"Deep Dungeon Dark Knight",275,77,162},
        {"Deep Dungeon Dark Knight",275,173,209},
        {"Deep Dungeon Dark Knight",275,144,185},
        {"Deep Dungeon Dark Knight",275,139,171},
        {"Deep Dungeon Dark Knight",275,87,54},
        {"Deep Dungeon Dark Knight",275,113,53},
        {"Deep Dungeon Dark Knight",275,22,117},
        {"Deep Dungeon Dark Knight",275,21,219},
        {"Deep Dungeon Dark Knight",275,114,193},
        {"Deep Dungeon Dark Knight",275,110,162},
        {"Deep Dungeon Dark Knight",275,168,159},
        {"Deep Dungeon Dark Knight",275,100,210},
        {"Deep Dungeon Dark Knight",275,121,16},
        {"Deep Dungeon Dark Knight",275,133,45},
        {"Deep Dungeon Dark Knight",275,218,41},
        {"Deep Dungeon Dark Knight",275,182,26},
        {"Deep Dungeon Dark Knight",275,138,23},
        {"Deep Dungeon Dark Knight",275,136,83},
        {"Deep Dungeon Dark Knight",275,179,61},
        {"Deep Dungeon Dark Knight",275,150,75},
        {"Deep Dungeon Dark Knight",275,240,175},
        {"Deep Dungeon Dark Knight",275,241,78},
        {"Deep Dungeon Dark Knight",275,216,119},
        {"Deep Dungeon Dark Knight",275,206,70},
        {"Deep Dungeon Dark Knight",275,180,99},
        {"Deep Dungeon Dark Knight",275,191,129},
        {"Deep Dungeon Dark Knight",275,208,149},
        {"Deep Dungeon Dark Knight",275,234,114},
        {"Deep Dungeon Dark Knight",275,238,142},
    }},
    {"Cubera Mines",850,500000,{
        {"Mine Digger",380,237,12},
        {"Mine Carrier",380,235,17},
        {"Mine Digger",380,185,115},
        {"Mine Carrier",380,204,88},
        {"Mine Carrier",380,146,8},
        {"Mine Digger",380,126,94},
        {"Mine Porter",380,126,94},
        {"Mine Porter",380,141,35},
        {"Mine Porter",380,105,79},
        {"Mine Driller",380,223,46},
        {"Dead Digger",400,153,99},
        {"Dead Digger",400,88,54},
    }},
    {"Temple of Arnil",1100,500000,{
        {"Temple Ogre",520,124,124},
        {"Temple Ogre",520,124,124},
        {"Temple Ogre",520,124,124},
        {"Temple Ogre",520,124,124},
        {"Temple Ogre",520,124,124},
        {"Temple Gramlin",525,124,124},
        {"Temple Gramlin",525,124,124},
        {"Temple Gramlin",525,124,124},
        {"Temple Gramlin",525,124,124},
        {"Temple Gramlin",525,124,124},
        {"Temple Gargoyle",530,124,124},
        {"Temple Gargoyle",530,124,124},
        {"Temple Gargoyle",530,124,124},
        {"Temple Gargoyle",530,124,124},
        {"Temple Gargoyle",530,124,124},
        {"Elite Temple Ogre",595,124,124},
        {"Elite Temple Ogre",595,124,124},
        {"Elite Temple Ogre",595,124,124},
        {"Elite Temple Ogre",595,124,124},
        {"Elite Temple Ogre",595,124,124},
        {"Elite Temple Gramlin",600,124,124},
        {"Elite Temple Gramlin",600,124,124},
        {"Elite Temple Gramlin",600,124,124},
        {"Elite Temple Gramlin",600,124,124},
        {"Elite Temple Gramlin",600,124,124},
        {"Elite Temple Gargoyle",625,124,124},
        {"Elite Temple Gargoyle",625,124,124},
        {"Elite Temple Gargoyle",625,124,124},
        {"Elite Temple Gargoyle",625,124,124},
        {"Elite Temple Gargoyle",625,124,124},
    }},
    {"Gray Aida",1150,500000,{
        {"Ashen Death tree",550,75,18},
        {"Ashen Death tree",550,80,42},
        {"Ashen Forest Orc",555,48,40},
        {"Ashen Forest Orc",555,68,57},
        {"Ashen Deathrider",555,51,68},
        {"Ashen Witch Queen",560,32,82},
        {"Elite Ashen Golem",560,20,59},
        {"Ashen Death tree",550,117,62},
        {"Ashen Death tree",550,87,71},
        {"Ashen Death tree",550,112,93},
        {"Ashen Forest Orc",555,71,89},
        {"Ashen Deathrider",555,88,119},
        {"Ashen Witch Queen",560,69,141},
        {"Elite Ashen Golem",560,46,108},
        {"Ashen Death tree",550,146,75},
        {"Ashen Death tree",550,127,83},
        {"Ashen Forest Orc",555,119,113},
        {"Ashen Forest Orc",555,149,102},
        {"Ashen Deathrider",555,145,134},
        {"Ashen Witch Queen",560,132,167},
        {"Elite Ashen Golem",560,98,160},
        {"Ashen Death tree",550,172,55},
        {"Ashen Forest Orc",555,189,84},
        {"Ashen Forest Orc",555,168,108},
        {"Ashen Deathrider",555,199,131},
        {"Ashen Deathrider",555,171,148},
        {"Ashen Witch Queen",560,203,157},
        {"Elite Ashen Golem",560,168,169},
        {"Ashen Death tree",550,179,18},
        {"Ashen Forest Orc",555,214,25},
        {"Ashen Forest Orc",555,191,52},
        {"Ashen Deathrider",555,240,51},
        {"Ashen Deathrider",555,220,84},
        {"Ashen Witch Queen",560,242,104},
        {"Elite Ashen Golem",560,227,127},
    }},
    {"Old Kethotum",700,250000,{
        {"Old Crimson Harpy",195,68,62},
        {"Old Crimson Harpy",195,41,58},
        {"Old Crimson Lycan",195,79,33},
        {"Old Crimson Lycan",195,79,33},
        {"Old Crimson Harpy",195,99,9},
        {"Old Crimson Harpy",195,99,9},
        {"Old Crimson Lycan",195,61,16},
        {"Old Crimson Lycan",195,61,16},
        {"Old Crimson Minos",195,38,10},
        {"Old Crimson Harpy",195,107,96},
        {"Old Crimson Harpy",195,147,95},
        {"Old Crimson Harpy",195,141,132},
        {"Old Crimson Lycan",195,165,14},
        {"Old Crimson Lycan",195,190,15},
        {"Old Crimson Harpy",195,190,15},
    }},
    {"Burning Kethotum",1200,1000000,{
        {"Crimson Lycan",585,68,62},
        {"Crimson Lycan",585,41,58},
        {"Crimson Lycan",585,79,33},
        {"Crimson Lycan",585,99,9},
        {"Crimson Lycan",585,61,16},
        {"Crimson Minos",585,38,10},
        {"Crimson Lycan",585,12,68},
        {"Crimson Lycan",585,107,96},
        {"Crimson Harpy",590,107,96},
        {"Crimson Harpy",590,147,95},
        {"Crimson Lycan",585,147,95},
        {"Crimson Harpy",590,141,132},
        {"Crimson Lycan",585,141,132},
        {"Crimson Lycan",585,165,14},
        {"Crimson Harpy",590,165,14},
        {"Crimson Lycan",585,190,15},
        {"Crimson Harpy",590,190,15},
    }},
    {"Kanturu Underground",1250,1000000,{
        {"Under Persona",615,108,88},
        {"Under Twin Tale",620,108,88},
        {"Under Persona",615,83,112},
        {"Under Twin Tale",620,83,112},
        {"Under Persona",615,55,9},
        {"Under Twin Tale",620,55,9},
        {"Under Dreadfear",620,55,9},
        {"Under Persona",615,38,68},
        {"Under Twin Tale",620,38,68},
        {"Under Persona",615,23,89},
        {"Under Twin Tale",620,23,89},
        {"Under Dreadfear",620,23,89},
        {"Under Persona",615,26,121},
        {"Under Twin Tale",620,26,121},
        {"Under Persona Elite",620,19,39},
        {"Under Twin Tale Elite",620,19,39},
        {"Under Dreadfear Elite",620,19,39},
        {"Under Persona",615,98,164},
        {"Under Twin Tale",620,98,164},
        {"Under Persona",615,55,145},
        {"Under Persona",615,17,188},
        {"Under Twin Tale",620,17,188},
        {"Under Dreadfear",620,17,188},
        {"Under Persona",615,52,191},
        {"Under Twin Tale",620,52,191},
        {"Under Persona",615,66,238},
        {"Under Twin Tale",620,66,238},
        {"Under Dreadfear",620,66,238},
        {"Under Persona",615,99,190},
        {"Under Twin Tale",620,99,190},
        {"Under Persona Elite",620,22,236},
        {"Under Twin Tale Elite",620,22,236},
        {"Under Dreadfear Elite",620,22,236},
        {"Under Persona",615,164,96},
        {"Under Twin Tale",620,164,96},
        {"Under Persona",615,196,53},
        {"Under Twin Tale",620,196,53},
        {"Under Persona",615,179,5},
        {"Under Twin Tale",620,179,5},
        {"Under Dreadfear",620,179,5},
        {"Under Persona",615,154,8},
        {"Under Twin Tale",620,154,8},
        {"Under Persona",615,154,53},
        {"Under Twin Tale",620,154,53},
        {"Under Dreadfear",620,154,53},
        {"Under Persona",615,115,34},
        {"Under Twin Tale",620,115,34},
        {"Under Persona Elite",620,100,12},
        {"Under Twin Tale Elite",620,100,12},
        {"Under Dreadfear Elite",620,100,12},
        {"Under Persona",615,150,231},
        {"Under Twin Tale",620,150,231},
        {"Under Dreadfear",620,150,231},
        {"Under Persona",615,126,189},
        {"Under Twin Tale",620,126,189},
        {"Under Persona",615,145,155},
        {"Under Twin Tale",620,145,155},
        {"Under Persona",615,163,192},
        {"Under Twin Tale",620,163,192},
        {"Under Persona",615,190,192},
        {"Under Twin Tale",620,190,192},
        {"Under Persona",615,180,231},
        {"Under Twin Tale",620,180,231},
        {"Under Dreadfear",620,180,231},
        {"Under Persona Elite",620,228,240},
        {"Under Twin Tale Elite",620,228,240},
        {"Under Dreadfear Elite",620,228,240},
        {"Under Persona",615,229,130},
        {"Under Twin Tale",620,229,130},
        {"Under Persona",615,237,170},
        {"Under Twin Tale",620,237,170},
        {"Under Dreadfear",620,237,170},
        {"Under Persona",615,246,101},
        {"Under Twin Tale",620,246,101},
        {"Under Persona",615,197,97},
        {"Under Twin Tale",620,197,97},
        {"Under Persona",615,164,140},
        {"Under Twin Tale",620,164,140},
        {"Under Persona",615,245,80},
        {"Under Twin Tale",620,245,80},
        {"Under Dreadfear",620,245,80},
        {"Under Persona Elite",620,210,13},
        {"Under Twin Tale Elite",620,210,13},
        {"Under Dreadfear Elite",620,210,13},
    }},
    {"Gore Tarkan",1350,1000000,{
        {"Gore Mutant",675,106,14},
        {"Gore Mutant",675,114,65},
        {"Gore Blood Wolf",678,69,8},
        {"Gore Blood Wolf",678,87,77},
        {"Gore Tantalos",680,59,68},
        {"Gore Beam Knight",680,30,25},
        {"Gore Blood Wolf Elite",685,19,52},
        {"Gore Knight Elite",685,19,52},
        {"Gore Tantalos Elite",685,19,52},
        {"Gore Mutant",675,206,136},
        {"Gore Mutant",675,172,188},
        {"Gore Blood Wolf",678,238,112},
        {"Gore Blood Wolf",678,171,214},
        {"Gore Tantalos",680,240,181},
        {"Gore Beam Knight",680,240,149},
        {"Gore Blood Wolf Elite",685,240,214},
        {"Gore Knight Elite",685,240,214},
        {"Gore Tantalos Elite",685,240,214},
        {"Gore Mutant",675,171,87},
        {"Gore Mutant",675,179,126},
        {"Gore Blood Wolf",678,208,109},
        {"Gore Blood Wolf",678,137,135},
        {"Gore Tantalos",680,120,95},
        {"Gore Beam Knight",680,112,137},
        {"Gore Blood Wolf Elite",685,76,109},
        {"Gore Knight Elite",685,76,109},
        {"Gore Tantalos Elite",685,76,109},
        {"Gore Mutant",675,123,164},
        {"Gore Mutant",675,120,206},
        {"Gore Blood Wolf",678,77,165},
        {"Gore Blood Wolf",678,101,233},
        {"Gore Tantalos",680,27,188},
        {"Gore Beam Knight",680,57,235},
        {"Gore Blood Wolf Elite",685,20,220},
        {"Gore Knight Elite",685,20,220},
        {"Gore Tantalos Elite",685,20,220},
        {"Gore Mutant",675,150,10},
        {"Gore Mutant",675,180,14},
        {"Gore Blood Wolf",678,167,67},
        {"Gore Blood Wolf",678,207,75},
        {"Gore Tantalos",680,208,13},
        {"Gore Beam Knight",680,232,56},
        {"Gore Blood Wolf Elite",685,239,27},
        {"Gore Knight Elite",685,239,27},
        {"Gore Tantalos Elite",685,239,27},
    }},
    {"Tormenta Island",1400,1000000,{
        {"Storm Guard",700,180,99},
        {"Storm Guard",700,180,150},
        {"Storm Reaper",705,180,150},
        {"Storm Guard",700,206,148},
        {"Storm Reaper",705,206,148},
        {"Storm Guard",700,204,181},
        {"Storm Reaper",705,204,181},
        {"Storm Fiend",710,204,181},
        {"Storm Guard",700,188,226},
        {"Storm Reaper",705,188,226},
        {"Storm Fiend",710,188,226},
        {"Storm Guard",700,220,222},
        {"Storm Reaper",705,220,222},
        {"Storm Fiend",710,220,222},
        {"Storm Guard",700,161,203},
        {"Storm Reaper",705,161,203},
        {"Storm Guard Elite",700,145,239},
        {"Storm Reaper Elite",705,145,239},
        {"Storm Fiend Elite",710,145,239},
        {"Storm Guard",700,166,156},
        {"Storm Guard",700,131,168},
        {"Storm Reaper",705,131,168},
        {"Storm Guard",700,85,241},
        {"Storm Reaper",705,85,241},
        {"Storm Fiend",710,85,241},
        {"Storm Guard",700,47,224},
        {"Storm Reaper",705,47,224},
        {"Storm Fiend",710,47,224},
        {"Storm Guard",700,71,170},
        {"Storm Reaper",705,71,170},
        {"Storm Guard",700,13,147},
        {"Storm Reaper",705,13,147},
        {"Storm Fiend",710,13,147},
        {"Storm Guard Elite",700,22,177},
        {"Storm Reaper Elite",705,22,177},
        {"Storm Fiend Elite",710,22,177},
        {"Storm Guard",700,100,105},
        {"Storm Guard",700,103,79},
        {"Storm Reaper",705,103,79},
        {"Storm Guard",700,134,12},
        {"Storm Reaper",705,134,12},
        {"Storm Fiend",710,134,12},
        {"Storm Guard",700,120,51},
        {"Storm Reaper",705,120,51},
        {"Storm Fiend",710,120,51},
        {"Storm Guard",700,160,41},
        {"Storm Reaper",705,160,41},
        {"Storm Fiend",710,160,41},
        {"Storm Guard Elite",700,171,11},
        {"Storm Reaper Elite",705,171,11},
        {"Storm Fiend Elite",710,171,11},
        {"Storm Guard",700,140,63},
        {"Storm Guard",700,170,81},
        {"Storm Reaper",705,170,81},
        {"Storm Guard",700,218,15},
        {"Storm Reaper",705,218,15},
        {"Storm Fiend",710,218,15},
        {"Storm Guard",700,232,53},
        {"Storm Reaper",705,232,53},
        {"Storm Fiend",710,232,53},
        {"Storm Guard",700,240,85},
        {"Storm Reaper",705,240,85},
        {"Storm Fiend",710,240,85},
        {"Storm Guard",700,242,134},
        {"Storm Reaper",705,242,134},
        {"Storm Fiend",710,242,134},
        {"Storm Guard",700,217,112},
        {"Storm Reaper",705,217,112},
        {"Storm Fiend",710,217,112},
        {"Storm Guard Elite",700,243,178},
        {"Storm Guard Elite",700,243,178},
        {"Storm Guard Elite",700,243,178},
        {"Storm Guard",700,105,166},
        {"Storm Guard",700,54,153},
        {"Storm Reaper",705,54,153},
        {"Storm Guard",700,37,99},
        {"Storm Reaper",705,37,99},
        {"Storm Guard",700,10,79},
        {"Storm Reaper",705,10,79},
        {"Storm Fiend",710,10,79},
        {"Storm Guard",700,28,43},
        {"Storm Reaper",705,28,43},
        {"Storm Fiend",710,28,43},
        {"Storm Guard",700,66,59},
        {"Storm Reaper",705,66,59},
        {"Storm Fiend",710,66,59},
        {"Storm Guard",700,30,41},
        {"Storm Reaper",705,30,41},
        {"Storm Fiend",710,30,41},
        {"Storm Guard Elite",700,36,15},
        {"Storm Reaper Elite",705,36,15},
        {"Storm Fiend Elite",710,36,15},
    }},
    {"Twisted Karutan",1450,1000000,{
        {"Twisted Crypta",900,240,92},
        {"Twisted Gollock",900,240,92},
        {"Twisted Condra",900,240,92},
        {"Twisted Crypta",900,233,161},
        {"Twisted Gollock",900,233,161},
        {"Twisted Condra",900,233,161},
        {"Twisted Crypta",900,162,23},
        {"Twisted Gollock",900,162,23},
        {"Twisted Condra",900,162,23},
        {"Twisted Crypta",900,29,147},
        {"Twisted Gollock",900,29,147},
        {"Twisted Condra",900,29,147},
        {"Twisted Crypta",900,127,227},
        {"Twisted Gollock",900,127,227},
        {"Twisted Condra",900,127,227},
        {"Twisted Crypta",900,203,29},
        {"Twisted Gollock",900,203,29},
        {"Twisted Condra",900,203,29},
        {"Twisted Crypta",900,236,229},
        {"Twisted Gollock",900,236,229},
        {"Twisted Condra",900,236,229},
        {"Twisted Crypta",900,71,28},
        {"Twisted Gollock",900,71,28},
        {"Twisted Condra",900,71,28},
        {"Twisted Crypta",900,34,57},
        {"Twisted Gollock",900,34,57},
        {"Twisted Condra",900,34,57},
        {"Twisted Crypta",900,44,215},
        {"Twisted Gollock",900,44,215},
        {"Twisted Condra",900,44,215},
        {"Twisted Crypta",900,183,109},
        {"Twisted Gollock",900,183,109},
        {"Twisted Condra",900,183,109},
        {"Twisted Crypta",900,227,117},
        {"Twisted Gollock",900,227,117},
        {"Twisted Condra",900,227,117},
        {"Twisted Crypta",900,192,70},
        {"Twisted Gollock",900,192,70},
        {"Twisted Condra",900,192,70},
        {"Twisted Crypta",900,219,82},
        {"Twisted Gollock",900,219,82},
        {"Twisted Condra",900,219,82},
        {"Twisted Crypta",900,191,206},
        {"Twisted Crypta",900,187,232},
        {"Twisted Gollock",900,187,232},
        {"Twisted Condra",900,187,232},
        {"Twisted Crypta",900,195,160},
        {"Twisted Gollock",900,195,160},
        {"Twisted Condra",900,195,160},
        {"Twisted Crypta",900,161,162},
        {"Twisted Gollock",900,161,162},
        {"Twisted Condra",900,161,162},
        {"Twisted Crypta",900,169,67},
        {"Twisted Gollock",900,169,67},
        {"Twisted Condra",900,169,67},
        {"Twisted Crypta",900,136,75},
        {"Twisted Gollock",900,136,75},
        {"Twisted Condra",900,136,75},
        {"Twisted Crypta",900,138,48},
        {"Twisted Gollock",900,138,48},
        {"Twisted Condra",900,138,48},
        {"Twisted Crypta",900,102,57},
        {"Twisted Gollock",900,102,57},
        {"Twisted Condra",900,102,57},
        {"Twisted Crypta",900,91,101},
        {"Twisted Gollock",900,91,101},
        {"Twisted Condra",900,91,101},
        {"Twisted Crypta",900,58,72},
        {"Twisted Gollock",900,58,72},
        {"Twisted Condra",900,58,72},
        {"Twisted Crypta",900,52,100},
        {"Twisted Gollock",900,52,100},
        {"Twisted Condra",900,52,100},
        {"Twisted Crypta",900,61,137},
        {"Twisted Gollock",900,61,137},
        {"Twisted Condra",900,61,137},
        {"Twisted Crypta",900,53,182},
        {"Twisted Gollock",900,53,182},
        {"Twisted Condra",900,53,182},
        {"Twisted Crypta",900,86,194},
        {"Twisted Gollock",900,86,194},
        {"Twisted Condra",900,86,194},
        {"Twisted Crypta",900,97,158},
        {"Twisted Gollock",900,97,158},
        {"Twisted Condra",900,97,158},
        {"Twisted Crypta",900,116,193},
        {"Twisted Gollock",900,116,193},
        {"Twisted Condra",900,116,193},
        {"Twisted Crypta Elite",910,213,64},
        {"Twisted Gollock Elite",910,212,63},
        {"Twisted Condra Elite",910,213,65},
        {"Twisted Crypta Elite",910,209,185},
        {"Twisted Gollock Elite",910,220,177},
        {"Twisted Condra Elite",910,208,186},
        {"Twisted Crypta Elite",910,113,41},
        {"Twisted Gollock Elite",910,112,41},
        {"Twisted Condra Elite",910,107,37},
        {"Twisted Crypta Elite",910,45,116},
        {"Twisted Gollock Elite",910,45,117},
        {"Twisted Condra Elite",910,45,115},
        {"Twisted Crypta Elite",910,107,229},
        {"Twisted Gollock Elite",910,107,228},
        {"Twisted Condra Elite",910,107,227},
    }},
    {"Kardamahal U.T.",1500,1000000,{
        {"Devil Sword",950,11,11},
        {"Devil Sword",950,10,37},
        {"Devil Sword",950,47,12},
        {"Devil Sword",950,70,11},
        {"Devil Sword",950,89,18},
        {"Devil Sword",950,80,63},
        {"Devil Sword",950,48,57},
        {"Devil Sword",950,63,88},
        {"Devil Sword",950,84,96},
        {"Devil Sword",950,106,81},
        {"Devil Sword",950,159,11},
        {"Devil Sword",950,198,14},
        {"Devil Sword",950,230,14},
        {"Devil Sword",950,242,31},
        {"Devil Sword",950,241,53},
        {"Devil Sword",950,241,88},
        {"Devil Sword",950,241,109},
        {"Devil Sword",950,217,136},
        {"Devil Sword",950,190,129},
        {"Devil Sword",950,165,130},
        {"Devil Sword",950,156,86},
        {"Devil Sword",950,151,60},
        {"Devil Sword",950,170,207},
        {"Devil Sword",950,174,230},
        {"Devil Sword",950,89,203},
        {"Devil Sword",950,51,218},
        {"Devil Sword",950,34,197},
        {"Devil Sword",950,210,208},
        {"Devil Sword",950,123,203},
        {"Devil Sword",950,231,179},
        {"Devil Sword",950,207,160},
        {"Devil Sword",950,116,148},
        {"Devil Scythe",950,11,11},
        {"Devil Scythe",950,10,37},
        {"Devil Scythe",950,47,12},
        {"Devil Scythe",950,70,11},
        {"Devil Scythe",950,89,18},
        {"Devil Scythe",950,80,63},
        {"Devil Scythe",950,48,57},
        {"Devil Scythe",950,63,88},
        {"Devil Scythe",950,84,96},
        {"Devil Scythe",950,106,81},
        {"Devil Scythe",950,159,11},
        {"Devil Scythe",950,198,14},
        {"Devil Scythe",950,230,14},
        {"Devil Scythe",950,242,31},
        {"Devil Scythe",950,241,53},
        {"Devil Scythe",950,241,88},
        {"Devil Scythe",950,241,109},
        {"Devil Scythe",950,217,136},
        {"Devil Scythe",950,190,129},
        {"Devil Scythe",950,165,130},
        {"Devil Scythe",950,156,86},
        {"Devil Scythe",950,151,60},
        {"Devil Scythe",950,170,207},
        {"Devil Scythe",950,174,230},
        {"Devil Scythe",950,89,203},
        {"Devil Scythe",950,51,218},
        {"Devil Scythe",950,34,197},
        {"Devil Scythe",950,210,208},
        {"Devil Scythe",950,123,203},
        {"Devil Scythe",950,231,179},
        {"Devil Scythe",950,207,160},
        {"Devil Scythe",950,116,148},
        {"Devil Sorcerer",950,11,11},
        {"Devil Sorcerer",950,10,37},
        {"Devil Sorcerer",950,47,12},
        {"Devil Sorcerer",950,70,11},
        {"Devil Sorcerer",950,89,18},
        {"Devil Sorcerer",950,80,63},
        {"Devil Sorcerer",950,48,57},
        {"Devil Sorcerer",950,63,88},
        {"Devil Sorcerer",950,84,96},
        {"Devil Sorcerer",950,106,81},
        {"Devil Sorcerer",950,159,11},
        {"Devil Sorcerer",950,198,14},
        {"Devil Sorcerer",950,230,14},
        {"Devil Sorcerer",950,242,31},
        {"Devil Sorcerer",950,241,53},
        {"Devil Sorcerer",950,241,88},
        {"Devil Sorcerer",950,241,109},
        {"Devil Sorcerer",950,217,136},
        {"Devil Sorcerer",950,190,129},
        {"Devil Sorcerer",950,165,130},
        {"Devil Sorcerer",950,156,86},
        {"Devil Sorcerer",950,151,60},
        {"Devil Sorcerer",950,170,207},
        {"Devil Sorcerer",950,174,230},
        {"Devil Sorcerer",950,89,203},
        {"Devil Sorcerer",950,51,218},
        {"Devil Sorcerer",950,34,197},
        {"Devil Sorcerer",950,210,208},
        {"Devil Sorcerer",950,123,203},
        {"Devil Sorcerer",950,231,179},
        {"Devil Sorcerer",950,207,160},
        {"Devil Sorcerer",950,116,148},
    }},
    {"Swamp of Doom",1550,1000000,{
        {"Shadow Master of Doom",1000,24,18},
        {"Shadow Master of Doom",1000,73,12},
        {"Shadow Master of Doom",1000,32,52},
        {"Shadow Master of Doom",1000,24,80},
        {"Shadow Master of Doom",1000,18,104},
        {"Shadow Master of Doom",1000,98,22},
        {"Shadow Master of Doom",1000,106,72},
        {"Shadow Master of Doom",1000,67,72},
        {"Shadow Master of Doom",1000,49,115},
        {"Shadow Master of Doom",1000,61,165},
        {"Shadow Master of Doom",1000,18,139},
        {"Shadow Master of Doom",1000,22,179},
        {"Shadow Master of Doom",1000,27,231},
        {"Shadow Master of Doom",1000,61,232},
        {"Shadow Master of Doom",1000,88,208},
        {"Shadow Master of Doom",1000,112,232},
        {"Shadow Master of Doom",1000,140,216},
        {"Shadow Master of Doom",1000,166,196},
        {"Shadow Master of Doom",1000,203,233},
        {"Shadow Master of Doom",1000,233,213},
        {"Shadow Master of Doom",1000,235,183},
        {"Shadow Master of Doom",1000,217,162},
        {"Shadow Master of Doom",1000,195,148},
        {"Shadow Master of Doom",1000,193,173},
        {"Shadow Master of Doom",1000,136,177},
        {"Shadow Master of Doom",1000,130,18},
        {"Shadow Master of Doom",1000,167,16},
        {"Shadow Master of Doom",1000,191,14},
        {"Shadow Master of Doom",1000,229,19},
        {"Shadow Master of Doom",1000,239,42},
        {"Shadow Master of Doom",1000,211,55},
        {"Shadow Master of Doom",1000,239,79},
        {"Shadow Master of Doom",1000,179,82},
        {"Shadow Master of Doom",1000,160,74},
        {"Shadow Master of Doom",1000,145,91},
        {"Shadow Master of Doom",1000,176,125},
        {"Shadow Master of Doom",1000,211,127},
        {"Shadow Master of Doom",1000,201,99},
        {"Shadow Master of Doom",1000,224,104},
    }},
}
local atributos = {"Strength","Dexterity","Vitality","Energy","Leadership"}
local curtos = {"/f","/a","/v","/e","/c"}
local anteriores = {"/addstr","/addagi","/addvit","/addene","/addcmd"}
local function enviar(index, texto)
    -- B9CMD: mensagem individual. Nunca transmitir saldo ou ficha ao mapa.
    local ok=false
    if type(GCChatTargetSend)=="function" then
        ok=pcall(function()
            local user=GetUser(index)
            if not user or user.Index~=index then error("destino") end
            local msg=tostring(texto)
            repeat
                local part=msg:sub(1,70)
                if GCChatTargetSend(user,index,"B9 | "..part)==false then error("chat") end
                msg=msg:sub(71)
            until #msg==0
        end)
    end
    GCNoticeSend(index,ok and 1 or 0,texto)
end
local function numero(n)
    if type(n) ~= "number" or n < 0 or n%1 ~= 0 then error("campo indisponivel") end
    return n
end
-- Dados conferidos nos dois perfis em Testar-Consultas.ps1.
-- As colunas seguem os nomes dos arquivos e nao presumem percentuais.
local campos = {
    [0] = {10,10,5,5,40,50,60,60,50,50,40,40},
    [1] = {10,10,5,5,40,50,60,60,50,50,40,40},
    [2] = {80,80,5,5,40,65,66,66,56,56,46,46},
    [3] = {320,320,5,5,40,75,70,70,60,60,50,50},
}
-- Inicio das faixas geradas
local faixas = {
    [0] = {"Free",1,4},
    [1] = {"Reservada",1,4},
    [2] = {"Ouro",6,16},
    [3] = {"Diamante",10,24},
}
-- Fim das faixas geradas
-- Horarios extraidos da agenda nativa pelo gerador do perfil.
local horarios = {
    bc = "Blood Castle|00:00 02:00 04:00 06:00 08:00 10:00 12:00 14:00 16:00 18:00 20:00 22:00",
    ds = "Devil Square|00:30 02:30 04:30 06:30 08:30 10:30 12:30 14:30 16:30 18:30 20:30 22:30",
    cc = "Chaos Castle|01:00 03:00 05:00 07:00 09:00 11:00 13:00 15:00 17:00 19:00 21:00 23:00",
    it = "Illusion Temple|01:30 05:30 09:30 13:30 17:30 21:30",
    red = "Red Dragon|00:15 04:15 08:15 12:15 16:15 20:15",
    golden = "Golden|00:25 04:25 08:25 12:25 16:25 20:25",
    wizard = "White Wizard|00:50 06:50 12:50 18:50",
    medusa = "Medusa|09:40 21:40",
}
local avisosAgenda = {
    [0] = "Agenda: Red Dragon em 15 min",
    [10] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [14] = "Agenda: Red Dragon em 1 min",
    [15] = "Agenda: Devil Square em 15 min",
    [20] = "Agenda: Golden em 5 min",
    [24] = "Agenda: Golden em 1 min",
    [35] = "Agenda: White Wizard em 15 min",
    [45] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [49] = "Agenda: White Wizard em 1 min",
    [75] = "Agenda: Illusion Temple em 15 min",
    [105] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [115] = "Agenda: Mercador Moss em 5 min",
    [119] = "Agenda: Mercador Moss em 1 min",
    [135] = "Agenda: Devil Square em 15 min",
    [165] = "Agenda: Chaos Castle em 15 min",
    [225] = "Agenda: Blood Castle em 15 min",
    [240] = "Agenda: Red Dragon em 15 min",
    [250] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [254] = "Agenda: Red Dragon em 1 min",
    [255] = "Agenda: Devil Square em 15 min",
    [260] = "Agenda: Golden em 5 min",
    [264] = "Agenda: Golden em 1 min",
    [285] = "Agenda: Chaos Castle em 15 min",
    [315] = "Agenda: Illusion Temple em 15 min",
    [345] = "Agenda: Blood Castle em 15 min",
    [375] = "Agenda: Devil Square em 15 min",
    [395] = "Agenda: White Wizard em 15 min",
    [405] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [409] = "Agenda: White Wizard em 1 min",
    [465] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [475] = "Agenda: Mercador Moss em 5 min",
    [479] = "Agenda: Mercador Moss em 1 min",
    [480] = "Agenda: Red Dragon em 15 min",
    [490] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [494] = "Agenda: Red Dragon em 1 min",
    [495] = "Agenda: Devil Square em 15 min",
    [500] = "Agenda: Golden em 5 min",
    [504] = "Agenda: Golden em 1 min",
    [525] = "Agenda: Chaos Castle em 15 min",
    [555] = "Agenda: Illusion Temple em 15 min",
    [565] = "Agenda: Medusa em 15 min",
    [575] = "Agenda: Medusa em 5 min",
    [579] = "Agenda: Medusa em 1 min",
    [585] = "Agenda: Blood Castle em 15 min",
    [615] = "Agenda: Devil Square em 15 min",
    [645] = "Agenda: Chaos Castle em 15 min",
    [655] = "Agenda: Boss Battle em 15 min",
    [669] = "Agenda: Boss Battle em 1 min",
    [705] = "Agenda: Blood Castle em 15 min",
    [720] = "Agenda: Red Dragon em 15 min",
    [730] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [734] = "Agenda: Red Dragon em 1 min",
    [735] = "Agenda: Devil Square em 15 min",
    [740] = "Agenda: Golden em 5 min",
    [744] = "Agenda: Golden em 1 min",
    [755] = "Agenda: White Wizard em 15 min",
    [765] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [769] = "Agenda: White Wizard em 1 min",
    [795] = "Agenda: Illusion Temple em 15 min",
    [825] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [835] = "Agenda: Mercador Moss em 5 min",
    [839] = "Agenda: Mercador Moss em 1 min",
    [855] = "Agenda: Devil Square em 15 min",
    [885] = "Agenda: Chaos Castle em 15 min",
    [945] = "Agenda: Blood Castle em 15 min",
    [960] = "Agenda: Red Dragon em 15 min",
    [970] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [974] = "Agenda: Red Dragon em 1 min",
    [975] = "Agenda: Devil Square em 15 min",
    [980] = "Agenda: Golden em 5 min",
    [984] = "Agenda: Golden em 1 min",
    [1005] = "Agenda: Chaos Castle em 15 min",
    [1035] = "Agenda: Illusion Temple em 15 min",
    [1065] = "Agenda: Blood Castle em 15 min",
    [1095] = "Agenda: Devil Square em 15 min",
    [1115] = "Agenda: White Wizard em 15 min",
    [1125] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [1129] = "Agenda: White Wizard em 1 min",
    [1185] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [1195] = "Agenda: Mercador Moss em 5 min",
    [1199] = "Agenda: Mercador Moss em 1 min",
    [1200] = "Agenda: Red Dragon em 15 min",
    [1210] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [1214] = "Agenda: Red Dragon em 1 min",
    [1215] = "Agenda: Devil Square em 15 min",
    [1220] = "Agenda: Golden em 5 min",
    [1224] = "Agenda: Golden em 1 min",
    [1245] = "Agenda: Chaos Castle em 15 min",
    [1275] = "Agenda: Illusion Temple em 15 min",
    [1285] = "Agenda: Medusa em 15 min",
    [1295] = "Agenda: Medusa em 5 min",
    [1299] = "Agenda: Medusa em 1 min",
    [1305] = "Agenda: Blood Castle em 15 min",
    [1335] = "Agenda: Devil Square em 15 min",
    [1365] = "Agenda: Chaos Castle em 15 min",
    [1375] = "Agenda: Boss Battle em 15 min",
    [1389] = "Agenda: Boss Battle em 1 min",
    [1425] = "Agenda: Blood Castle em 15 min",
    [1440] = "Agenda: Red Dragon em 15 min",
    [1450] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [1454] = "Agenda: Red Dragon em 1 min",
    [1455] = "Agenda: Devil Square em 15 min",
    [1460] = "Agenda: Golden em 5 min",
    [1464] = "Agenda: Golden em 1 min",
    [1475] = "Agenda: White Wizard em 15 min",
    [1485] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [1489] = "Agenda: White Wizard em 1 min",
    [1515] = "Agenda: Illusion Temple em 15 min",
    [1545] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [1555] = "Agenda: Mercador Moss em 5 min",
    [1559] = "Agenda: Mercador Moss em 1 min",
    [1575] = "Agenda: Devil Square em 15 min",
    [1605] = "Agenda: Chaos Castle em 15 min",
    [1665] = "Agenda: Blood Castle em 15 min",
    [1680] = "Agenda: Red Dragon em 15 min",
    [1690] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [1694] = "Agenda: Red Dragon em 1 min",
    [1695] = "Agenda: Devil Square em 15 min",
    [1700] = "Agenda: Golden em 5 min",
    [1704] = "Agenda: Golden em 1 min",
    [1725] = "Agenda: Chaos Castle em 15 min",
    [1755] = "Agenda: Illusion Temple em 15 min",
    [1785] = "Agenda: Blood Castle em 15 min",
    [1815] = "Agenda: Devil Square em 15 min",
    [1835] = "Agenda: White Wizard em 15 min",
    [1845] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [1849] = "Agenda: White Wizard em 1 min",
    [1905] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [1915] = "Agenda: Mercador Moss em 5 min",
    [1919] = "Agenda: Mercador Moss em 1 min",
    [1920] = "Agenda: Red Dragon em 15 min",
    [1930] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [1934] = "Agenda: Red Dragon em 1 min",
    [1935] = "Agenda: Devil Square em 15 min",
    [1940] = "Agenda: Golden em 5 min",
    [1944] = "Agenda: Golden em 1 min",
    [1965] = "Agenda: Chaos Castle em 15 min",
    [1995] = "Agenda: Illusion Temple em 15 min",
    [2005] = "Agenda: Medusa em 15 min",
    [2015] = "Agenda: Medusa em 5 min",
    [2019] = "Agenda: Medusa em 1 min",
    [2025] = "Agenda: Blood Castle em 15 min",
    [2055] = "Agenda: Devil Square em 15 min",
    [2085] = "Agenda: Chaos Castle em 15 min",
    [2095] = "Agenda: Boss Battle em 15 min",
    [2109] = "Agenda: Boss Battle em 1 min",
    [2145] = "Agenda: Blood Castle em 15 min",
    [2160] = "Agenda: Red Dragon em 15 min",
    [2170] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [2174] = "Agenda: Red Dragon em 1 min",
    [2175] = "Agenda: Devil Square em 15 min",
    [2180] = "Agenda: Golden em 5 min",
    [2184] = "Agenda: Golden em 1 min",
    [2195] = "Agenda: White Wizard em 15 min",
    [2205] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [2209] = "Agenda: White Wizard em 1 min",
    [2235] = "Agenda: Illusion Temple em 15 min",
    [2265] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [2275] = "Agenda: Mercador Moss em 5 min",
    [2279] = "Agenda: Mercador Moss em 1 min",
    [2295] = "Agenda: Devil Square em 15 min",
    [2325] = "Agenda: Chaos Castle em 15 min",
    [2385] = "Agenda: Blood Castle em 15 min",
    [2400] = "Agenda: Red Dragon em 15 min",
    [2410] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [2414] = "Agenda: Red Dragon em 1 min",
    [2415] = "Agenda: Devil Square em 15 min",
    [2420] = "Agenda: Golden em 5 min",
    [2424] = "Agenda: Golden em 1 min",
    [2445] = "Agenda: Chaos Castle em 15 min",
    [2475] = "Agenda: Illusion Temple em 15 min",
    [2505] = "Agenda: Blood Castle em 15 min",
    [2535] = "Agenda: Devil Square em 15 min",
    [2555] = "Agenda: White Wizard em 15 min",
    [2565] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [2569] = "Agenda: White Wizard em 1 min",
    [2625] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [2635] = "Agenda: Mercador Moss em 5 min",
    [2639] = "Agenda: Mercador Moss em 1 min",
    [2640] = "Agenda: Red Dragon em 15 min",
    [2650] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [2654] = "Agenda: Red Dragon em 1 min",
    [2655] = "Agenda: Devil Square em 15 min",
    [2660] = "Agenda: Golden em 5 min",
    [2664] = "Agenda: Golden em 1 min",
    [2685] = "Agenda: Chaos Castle em 15 min",
    [2715] = "Agenda: Illusion Temple em 15 min",
    [2725] = "Agenda: Medusa em 15 min",
    [2735] = "Agenda: Medusa em 5 min",
    [2739] = "Agenda: Medusa em 1 min",
    [2745] = "Agenda: Blood Castle em 15 min",
    [2775] = "Agenda: Devil Square em 15 min",
    [2805] = "Agenda: Chaos Castle em 15 min",
    [2815] = "Agenda: Boss Battle em 15 min",
    [2829] = "Agenda: Boss Battle em 1 min",
    [2865] = "Agenda: Blood Castle em 15 min",
    [2880] = "Agenda: Red Dragon em 15 min",
    [2890] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [2894] = "Agenda: Red Dragon em 1 min",
    [2895] = "Agenda: Devil Square em 15 min",
    [2900] = "Agenda: Golden em 5 min",
    [2904] = "Agenda: Golden em 1 min",
    [2915] = "Agenda: White Wizard em 15 min",
    [2925] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [2929] = "Agenda: White Wizard em 1 min",
    [2955] = "Agenda: Illusion Temple em 15 min",
    [2985] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [2995] = "Agenda: Mercador Moss em 5 min",
    [2999] = "Agenda: Mercador Moss em 1 min",
    [3015] = "Agenda: Devil Square em 15 min",
    [3045] = "Agenda: Chaos Castle em 15 min",
    [3105] = "Agenda: Blood Castle em 15 min",
    [3120] = "Agenda: Red Dragon em 15 min",
    [3130] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [3134] = "Agenda: Red Dragon em 1 min",
    [3135] = "Agenda: Devil Square em 15 min",
    [3140] = "Agenda: Golden em 5 min",
    [3144] = "Agenda: Golden em 1 min",
    [3165] = "Agenda: Chaos Castle em 15 min",
    [3195] = "Agenda: Illusion Temple em 15 min",
    [3225] = "Agenda: Blood Castle em 15 min",
    [3255] = "Agenda: Devil Square em 15 min",
    [3275] = "Agenda: White Wizard em 15 min",
    [3285] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [3289] = "Agenda: White Wizard em 1 min",
    [3345] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [3355] = "Agenda: Mercador Moss em 5 min",
    [3359] = "Agenda: Mercador Moss em 1 min",
    [3360] = "Agenda: Red Dragon em 15 min",
    [3370] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [3374] = "Agenda: Red Dragon em 1 min",
    [3375] = "Agenda: Devil Square em 15 min",
    [3380] = "Agenda: Golden em 5 min",
    [3384] = "Agenda: Golden em 1 min",
    [3405] = "Agenda: Chaos Castle em 15 min",
    [3435] = "Agenda: Illusion Temple em 15 min",
    [3445] = "Agenda: Medusa em 15 min",
    [3455] = "Agenda: Medusa em 5 min",
    [3459] = "Agenda: Medusa em 1 min",
    [3465] = "Agenda: Blood Castle em 15 min",
    [3495] = "Agenda: Devil Square em 15 min",
    [3525] = "Agenda: Chaos Castle em 15 min",
    [3535] = "Agenda: Boss Battle em 15 min",
    [3549] = "Agenda: Boss Battle em 1 min",
    [3585] = "Agenda: Blood Castle em 15 min",
    [3600] = "Agenda: Red Dragon em 15 min",
    [3610] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [3614] = "Agenda: Red Dragon em 1 min",
    [3615] = "Agenda: Devil Square em 15 min",
    [3620] = "Agenda: Golden em 5 min",
    [3624] = "Agenda: Golden em 1 min",
    [3635] = "Agenda: White Wizard em 15 min",
    [3645] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [3649] = "Agenda: White Wizard em 1 min",
    [3675] = "Agenda: Illusion Temple em 15 min",
    [3705] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [3715] = "Agenda: Mercador Moss em 5 min",
    [3719] = "Agenda: Mercador Moss em 1 min",
    [3735] = "Agenda: Devil Square em 15 min",
    [3765] = "Agenda: Chaos Castle em 15 min",
    [3825] = "Agenda: Blood Castle em 15 min",
    [3840] = "Agenda: Red Dragon em 15 min",
    [3850] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [3854] = "Agenda: Red Dragon em 1 min",
    [3855] = "Agenda: Devil Square em 15 min",
    [3860] = "Agenda: Golden em 5 min",
    [3864] = "Agenda: Golden em 1 min",
    [3885] = "Agenda: Chaos Castle em 15 min",
    [3915] = "Agenda: Illusion Temple em 15 min",
    [3945] = "Agenda: Blood Castle em 15 min",
    [3975] = "Agenda: Devil Square em 15 min",
    [3995] = "Agenda: White Wizard em 15 min",
    [4005] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [4009] = "Agenda: White Wizard em 1 min",
    [4065] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [4075] = "Agenda: Mercador Moss em 5 min",
    [4079] = "Agenda: Mercador Moss em 1 min",
    [4080] = "Agenda: Red Dragon em 15 min",
    [4090] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [4094] = "Agenda: Red Dragon em 1 min",
    [4095] = "Agenda: Devil Square em 15 min",
    [4100] = "Agenda: Golden em 5 min",
    [4104] = "Agenda: Golden em 1 min",
    [4125] = "Agenda: Chaos Castle em 15 min",
    [4155] = "Agenda: Illusion Temple em 15 min",
    [4165] = "Agenda: Medusa em 15 min",
    [4175] = "Agenda: Medusa em 5 min",
    [4179] = "Agenda: Medusa em 1 min",
    [4185] = "Agenda: Blood Castle em 15 min",
    [4215] = "Agenda: Devil Square em 15 min",
    [4245] = "Agenda: Chaos Castle em 15 min",
    [4255] = "Agenda: Boss Battle em 15 min",
    [4269] = "Agenda: Boss Battle em 1 min",
    [4305] = "Agenda: Blood Castle em 15 min",
    [4320] = "Agenda: Red Dragon em 15 min",
    [4330] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [4334] = "Agenda: Red Dragon em 1 min",
    [4335] = "Agenda: Devil Square em 15 min",
    [4340] = "Agenda: Golden em 5 min",
    [4344] = "Agenda: Golden em 1 min",
    [4355] = "Agenda: White Wizard em 15 min",
    [4365] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [4369] = "Agenda: White Wizard em 1 min",
    [4395] = "Agenda: Illusion Temple em 15 min",
    [4425] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [4435] = "Agenda: Mercador Moss em 5 min",
    [4439] = "Agenda: Mercador Moss em 1 min",
    [4455] = "Agenda: Devil Square em 15 min",
    [4485] = "Agenda: Chaos Castle em 15 min",
    [4545] = "Agenda: Blood Castle em 15 min",
    [4560] = "Agenda: Red Dragon em 15 min",
    [4570] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [4574] = "Agenda: Red Dragon em 1 min",
    [4575] = "Agenda: Devil Square em 15 min",
    [4580] = "Agenda: Golden em 5 min",
    [4584] = "Agenda: Golden em 1 min",
    [4605] = "Agenda: Chaos Castle em 15 min",
    [4635] = "Agenda: Illusion Temple em 15 min",
    [4665] = "Agenda: Blood Castle em 15 min",
    [4695] = "Agenda: Devil Square em 15 min",
    [4715] = "Agenda: White Wizard em 15 min",
    [4725] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [4729] = "Agenda: White Wizard em 1 min",
    [4785] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [4795] = "Agenda: Mercador Moss em 5 min",
    [4799] = "Agenda: Mercador Moss em 1 min",
    [4800] = "Agenda: Red Dragon em 15 min",
    [4810] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [4814] = "Agenda: Red Dragon em 1 min",
    [4815] = "Agenda: Devil Square em 15 min",
    [4820] = "Agenda: Golden em 5 min",
    [4824] = "Agenda: Golden em 1 min",
    [4845] = "Agenda: Chaos Castle em 15 min",
    [4875] = "Agenda: Illusion Temple em 15 min",
    [4885] = "Agenda: Medusa em 15 min",
    [4895] = "Agenda: Medusa em 5 min",
    [4899] = "Agenda: Medusa em 1 min",
    [4905] = "Agenda: Blood Castle em 15 min",
    [4935] = "Agenda: Devil Square em 15 min",
    [4965] = "Agenda: Chaos Castle em 15 min",
    [4975] = "Agenda: Boss Battle em 15 min",
    [4989] = "Agenda: Boss Battle em 1 min",
    [5025] = "Agenda: Blood Castle em 15 min",
    [5040] = "Agenda: Red Dragon em 15 min",
    [5050] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [5054] = "Agenda: Red Dragon em 1 min",
    [5055] = "Agenda: Devil Square em 15 min",
    [5060] = "Agenda: Golden em 5 min",
    [5064] = "Agenda: Golden em 1 min",
    [5075] = "Agenda: White Wizard em 15 min",
    [5085] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [5089] = "Agenda: White Wizard em 1 min",
    [5115] = "Agenda: Illusion Temple em 15 min",
    [5145] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [5155] = "Agenda: Mercador Moss em 5 min",
    [5159] = "Agenda: Mercador Moss em 1 min",
    [5175] = "Agenda: Devil Square em 15 min",
    [5205] = "Agenda: Chaos Castle em 15 min",
    [5265] = "Agenda: Blood Castle em 15 min",
    [5280] = "Agenda: Red Dragon em 15 min",
    [5290] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [5294] = "Agenda: Red Dragon em 1 min",
    [5295] = "Agenda: Devil Square em 15 min",
    [5300] = "Agenda: Golden em 5 min",
    [5304] = "Agenda: Golden em 1 min",
    [5325] = "Agenda: Chaos Castle em 15 min",
    [5355] = "Agenda: Illusion Temple em 15 min",
    [5385] = "Agenda: Blood Castle em 15 min",
    [5415] = "Agenda: Devil Square em 15 min",
    [5435] = "Agenda: White Wizard em 15 min",
    [5445] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [5449] = "Agenda: White Wizard em 1 min",
    [5505] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [5515] = "Agenda: Mercador Moss em 5 min",
    [5519] = "Agenda: Mercador Moss em 1 min",
    [5520] = "Agenda: Red Dragon em 15 min",
    [5530] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [5534] = "Agenda: Red Dragon em 1 min",
    [5535] = "Agenda: Devil Square em 15 min / Crywolf em 15 min",
    [5540] = "Agenda: Golden em 5 min",
    [5544] = "Agenda: Golden em 1 min",
    [5545] = "Agenda: Crywolf em 5 min",
    [5549] = "Agenda: Crywolf em 1 min",
    [5565] = "Agenda: Chaos Castle em 15 min",
    [5595] = "Agenda: Illusion Temple em 15 min",
    [5605] = "Agenda: Medusa em 15 min",
    [5615] = "Agenda: Medusa em 5 min",
    [5619] = "Agenda: Medusa em 1 min",
    [5625] = "Agenda: Blood Castle em 15 min",
    [5655] = "Agenda: Devil Square em 15 min",
    [5685] = "Agenda: Chaos Castle em 15 min",
    [5695] = "Agenda: Boss Battle em 15 min",
    [5709] = "Agenda: Boss Battle em 1 min",
    [5745] = "Agenda: Blood Castle em 15 min",
    [5760] = "Agenda: Red Dragon em 15 min",
    [5770] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [5774] = "Agenda: Red Dragon em 1 min",
    [5775] = "Agenda: Devil Square em 15 min",
    [5780] = "Agenda: Golden em 5 min",
    [5784] = "Agenda: Golden em 1 min",
    [5795] = "Agenda: White Wizard em 15 min",
    [5805] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [5809] = "Agenda: White Wizard em 1 min",
    [5835] = "Agenda: Illusion Temple em 15 min",
    [5865] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [5875] = "Agenda: Mercador Moss em 5 min",
    [5879] = "Agenda: Mercador Moss em 1 min",
    [5895] = "Agenda: Devil Square em 15 min",
    [5925] = "Agenda: Chaos Castle em 15 min",
    [5985] = "Agenda: Blood Castle em 15 min",
    [6000] = "Agenda: Red Dragon em 15 min",
    [6010] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [6014] = "Agenda: Red Dragon em 1 min",
    [6015] = "Agenda: Devil Square em 15 min",
    [6020] = "Agenda: Golden em 5 min",
    [6024] = "Agenda: Golden em 1 min",
    [6045] = "Agenda: Chaos Castle em 15 min",
    [6075] = "Agenda: Illusion Temple em 15 min",
    [6105] = "Agenda: Blood Castle em 15 min",
    [6135] = "Agenda: Devil Square em 15 min",
    [6155] = "Agenda: White Wizard em 15 min",
    [6165] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [6169] = "Agenda: White Wizard em 1 min",
    [6225] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [6235] = "Agenda: Mercador Moss em 5 min",
    [6239] = "Agenda: Mercador Moss em 1 min",
    [6240] = "Agenda: Red Dragon em 15 min",
    [6250] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [6254] = "Agenda: Red Dragon em 1 min",
    [6255] = "Agenda: Devil Square em 15 min",
    [6260] = "Agenda: Golden em 5 min",
    [6264] = "Agenda: Golden em 1 min",
    [6285] = "Agenda: Chaos Castle em 15 min",
    [6315] = "Agenda: Illusion Temple em 15 min",
    [6325] = "Agenda: Medusa em 15 min",
    [6335] = "Agenda: Medusa em 5 min",
    [6339] = "Agenda: Medusa em 1 min",
    [6345] = "Agenda: Blood Castle em 15 min",
    [6375] = "Agenda: Devil Square em 15 min",
    [6405] = "Agenda: Chaos Castle em 15 min",
    [6415] = "Agenda: Boss Battle em 15 min",
    [6429] = "Agenda: Boss Battle em 1 min",
    [6465] = "Agenda: Blood Castle em 15 min",
    [6480] = "Agenda: Red Dragon em 15 min",
    [6490] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [6494] = "Agenda: Red Dragon em 1 min",
    [6495] = "Agenda: Devil Square em 15 min",
    [6500] = "Agenda: Golden em 5 min",
    [6504] = "Agenda: Golden em 1 min",
    [6515] = "Agenda: White Wizard em 15 min",
    [6525] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [6529] = "Agenda: White Wizard em 1 min",
    [6555] = "Agenda: Illusion Temple em 15 min",
    [6585] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [6595] = "Agenda: Mercador Moss em 5 min",
    [6599] = "Agenda: Mercador Moss em 1 min",
    [6615] = "Agenda: Devil Square em 15 min",
    [6645] = "Agenda: Chaos Castle em 15 min",
    [6705] = "Agenda: Blood Castle em 15 min",
    [6720] = "Agenda: Red Dragon em 15 min",
    [6730] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [6734] = "Agenda: Red Dragon em 1 min",
    [6735] = "Agenda: Devil Square em 15 min",
    [6740] = "Agenda: Golden em 5 min",
    [6744] = "Agenda: Golden em 1 min",
    [6765] = "Agenda: Chaos Castle em 15 min",
    [6795] = "Agenda: Illusion Temple em 15 min",
    [6825] = "Agenda: Blood Castle em 15 min",
    [6855] = "Agenda: Devil Square em 15 min",
    [6875] = "Agenda: White Wizard em 15 min",
    [6885] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [6889] = "Agenda: White Wizard em 1 min",
    [6945] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [6955] = "Agenda: Mercador Moss em 5 min",
    [6959] = "Agenda: Mercador Moss em 1 min",
    [6960] = "Agenda: Red Dragon em 15 min",
    [6970] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [6974] = "Agenda: Red Dragon em 1 min",
    [6975] = "Agenda: Devil Square em 15 min",
    [6980] = "Agenda: Golden em 5 min",
    [6984] = "Agenda: Golden em 1 min",
    [7005] = "Agenda: Chaos Castle em 15 min",
    [7035] = "Agenda: Illusion Temple em 15 min",
    [7045] = "Agenda: Medusa em 15 min",
    [7055] = "Agenda: Medusa em 5 min",
    [7059] = "Agenda: Medusa em 1 min",
    [7065] = "Agenda: Blood Castle em 15 min",
    [7095] = "Agenda: Devil Square em 15 min",
    [7125] = "Agenda: Chaos Castle em 15 min",
    [7135] = "Agenda: Boss Battle em 15 min",
    [7149] = "Agenda: Boss Battle em 1 min",
    [7185] = "Agenda: Blood Castle em 15 min",
    [7200] = "Agenda: Red Dragon em 15 min",
    [7210] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [7214] = "Agenda: Red Dragon em 1 min",
    [7215] = "Agenda: Devil Square em 15 min",
    [7220] = "Agenda: Golden em 5 min",
    [7224] = "Agenda: Golden em 1 min",
    [7235] = "Agenda: White Wizard em 15 min",
    [7245] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [7249] = "Agenda: White Wizard em 1 min",
    [7275] = "Agenda: Illusion Temple em 15 min",
    [7305] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [7315] = "Agenda: Mercador Moss em 5 min",
    [7319] = "Agenda: Mercador Moss em 1 min",
    [7335] = "Agenda: Devil Square em 15 min",
    [7365] = "Agenda: Chaos Castle em 15 min",
    [7425] = "Agenda: Blood Castle em 15 min",
    [7440] = "Agenda: Red Dragon em 15 min",
    [7450] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [7454] = "Agenda: Red Dragon em 1 min",
    [7455] = "Agenda: Devil Square em 15 min",
    [7460] = "Agenda: Golden em 5 min",
    [7464] = "Agenda: Golden em 1 min",
    [7485] = "Agenda: Chaos Castle em 15 min",
    [7515] = "Agenda: Illusion Temple em 15 min",
    [7545] = "Agenda: Blood Castle em 15 min",
    [7575] = "Agenda: Devil Square em 15 min",
    [7595] = "Agenda: White Wizard em 15 min",
    [7605] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [7609] = "Agenda: White Wizard em 1 min",
    [7665] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [7675] = "Agenda: Mercador Moss em 5 min",
    [7679] = "Agenda: Mercador Moss em 1 min",
    [7680] = "Agenda: Red Dragon em 15 min",
    [7690] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [7694] = "Agenda: Red Dragon em 1 min",
    [7695] = "Agenda: Devil Square em 15 min",
    [7700] = "Agenda: Golden em 5 min",
    [7704] = "Agenda: Golden em 1 min",
    [7725] = "Agenda: Chaos Castle em 15 min",
    [7755] = "Agenda: Illusion Temple em 15 min",
    [7765] = "Agenda: Medusa em 15 min",
    [7775] = "Agenda: Medusa em 5 min",
    [7779] = "Agenda: Medusa em 1 min",
    [7785] = "Agenda: Blood Castle em 15 min",
    [7815] = "Agenda: Devil Square em 15 min",
    [7830] = "Agenda: Arca Battle em 15 min",
    [7840] = "Agenda: Arca Battle em 5 min",
    [7844] = "Agenda: Arca Battle em 1 min",
    [7845] = "Agenda: Chaos Castle em 15 min",
    [7855] = "Agenda: Boss Battle em 15 min",
    [7869] = "Agenda: Boss Battle em 1 min",
    [7905] = "Agenda: Blood Castle em 15 min",
    [7920] = "Agenda: Red Dragon em 15 min",
    [7930] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [7934] = "Agenda: Red Dragon em 1 min",
    [7935] = "Agenda: Devil Square em 15 min",
    [7940] = "Agenda: Golden em 5 min",
    [7944] = "Agenda: Golden em 1 min",
    [7955] = "Agenda: White Wizard em 15 min",
    [7965] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [7969] = "Agenda: White Wizard em 1 min",
    [7995] = "Agenda: Illusion Temple em 15 min",
    [8025] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [8035] = "Agenda: Mercador Moss em 5 min",
    [8039] = "Agenda: Mercador Moss em 1 min",
    [8055] = "Agenda: Devil Square em 15 min",
    [8085] = "Agenda: Chaos Castle em 15 min",
    [8145] = "Agenda: Blood Castle em 15 min",
    [8160] = "Agenda: Red Dragon em 15 min",
    [8170] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [8174] = "Agenda: Red Dragon em 1 min",
    [8175] = "Agenda: Devil Square em 15 min",
    [8180] = "Agenda: Golden em 5 min",
    [8184] = "Agenda: Golden em 1 min",
    [8205] = "Agenda: Chaos Castle em 15 min",
    [8235] = "Agenda: Illusion Temple em 15 min",
    [8265] = "Agenda: Blood Castle em 15 min",
    [8295] = "Agenda: Devil Square em 15 min",
    [8315] = "Agenda: White Wizard em 15 min",
    [8325] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [8329] = "Agenda: White Wizard em 1 min",
    [8385] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [8395] = "Agenda: Mercador Moss em 5 min",
    [8399] = "Agenda: Mercador Moss em 1 min",
    [8400] = "Agenda: Red Dragon em 15 min",
    [8410] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [8414] = "Agenda: Red Dragon em 1 min",
    [8415] = "Agenda: Devil Square em 15 min",
    [8420] = "Agenda: Golden em 5 min",
    [8424] = "Agenda: Golden em 1 min",
    [8445] = "Agenda: Chaos Castle em 15 min",
    [8475] = "Agenda: Illusion Temple em 15 min",
    [8485] = "Agenda: Medusa em 15 min",
    [8495] = "Agenda: Medusa em 5 min",
    [8499] = "Agenda: Medusa em 1 min",
    [8505] = "Agenda: Blood Castle em 15 min",
    [8535] = "Agenda: Devil Square em 15 min",
    [8565] = "Agenda: Chaos Castle em 15 min",
    [8575] = "Agenda: Boss Battle em 15 min",
    [8589] = "Agenda: Boss Battle em 1 min",
    [8625] = "Agenda: Blood Castle em 15 min",
    [8640] = "Agenda: Red Dragon em 15 min",
    [8650] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [8654] = "Agenda: Red Dragon em 1 min",
    [8655] = "Agenda: Devil Square em 15 min",
    [8660] = "Agenda: Golden em 5 min",
    [8664] = "Agenda: Golden em 1 min",
    [8675] = "Agenda: White Wizard em 15 min",
    [8685] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [8689] = "Agenda: White Wizard em 1 min",
    [8715] = "Agenda: Illusion Temple em 15 min",
    [8745] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [8755] = "Agenda: Mercador Moss em 5 min",
    [8759] = "Agenda: Mercador Moss em 1 min",
    [8775] = "Agenda: Devil Square em 15 min",
    [8805] = "Agenda: Chaos Castle em 15 min",
    [8865] = "Agenda: Blood Castle em 15 min",
    [8880] = "Agenda: Red Dragon em 15 min",
    [8890] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [8894] = "Agenda: Red Dragon em 1 min",
    [8895] = "Agenda: Devil Square em 15 min",
    [8900] = "Agenda: Golden em 5 min",
    [8904] = "Agenda: Golden em 1 min",
    [8925] = "Agenda: Chaos Castle em 15 min",
    [8955] = "Agenda: Illusion Temple em 15 min",
    [8985] = "Agenda: Blood Castle em 15 min",
    [9015] = "Agenda: Devil Square em 15 min",
    [9035] = "Agenda: White Wizard em 15 min",
    [9045] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [9049] = "Agenda: White Wizard em 1 min",
    [9105] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [9115] = "Agenda: Mercador Moss em 5 min",
    [9119] = "Agenda: Mercador Moss em 1 min",
    [9120] = "Agenda: Red Dragon em 15 min",
    [9130] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [9134] = "Agenda: Red Dragon em 1 min",
    [9135] = "Agenda: Devil Square em 15 min",
    [9140] = "Agenda: Golden em 5 min",
    [9144] = "Agenda: Golden em 1 min",
    [9165] = "Agenda: Chaos Castle em 15 min",
    [9195] = "Agenda: Illusion Temple em 15 min",
    [9205] = "Agenda: Medusa em 15 min",
    [9215] = "Agenda: Medusa em 5 min",
    [9219] = "Agenda: Medusa em 1 min",
    [9225] = "Agenda: Blood Castle em 15 min",
    [9255] = "Agenda: Devil Square em 15 min",
    [9285] = "Agenda: Chaos Castle em 15 min",
    [9295] = "Agenda: Boss Battle em 15 min",
    [9309] = "Agenda: Boss Battle em 1 min",
    [9345] = "Agenda: Blood Castle em 15 min",
    [9360] = "Agenda: Red Dragon em 15 min",
    [9370] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [9374] = "Agenda: Red Dragon em 1 min",
    [9375] = "Agenda: Devil Square em 15 min",
    [9380] = "Agenda: Golden em 5 min",
    [9384] = "Agenda: Golden em 1 min",
    [9395] = "Agenda: White Wizard em 15 min",
    [9405] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [9409] = "Agenda: White Wizard em 1 min",
    [9435] = "Agenda: Illusion Temple em 15 min",
    [9465] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [9475] = "Agenda: Mercador Moss em 5 min",
    [9479] = "Agenda: Mercador Moss em 1 min",
    [9495] = "Agenda: Devil Square em 15 min",
    [9525] = "Agenda: Chaos Castle em 15 min",
    [9585] = "Agenda: Blood Castle em 15 min",
    [9600] = "Agenda: Red Dragon em 15 min",
    [9610] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [9614] = "Agenda: Red Dragon em 1 min",
    [9615] = "Agenda: Devil Square em 15 min",
    [9620] = "Agenda: Golden em 5 min",
    [9624] = "Agenda: Golden em 1 min",
    [9645] = "Agenda: Chaos Castle em 15 min",
    [9675] = "Agenda: Illusion Temple em 15 min",
    [9705] = "Agenda: Blood Castle em 15 min",
    [9735] = "Agenda: Devil Square em 15 min",
    [9755] = "Agenda: White Wizard em 15 min",
    [9765] = "Agenda: Chaos Castle em 15 min / White Wizard em 5 min",
    [9769] = "Agenda: White Wizard em 1 min",
    [9825] = "Agenda: Blood Castle em 15 min / Mercador Moss em 15 min",
    [9835] = "Agenda: Mercador Moss em 5 min",
    [9839] = "Agenda: Mercador Moss em 1 min",
    [9840] = "Agenda: Red Dragon em 15 min",
    [9850] = "Agenda: Red Dragon em 5 min / Golden em 15 min",
    [9854] = "Agenda: Red Dragon em 1 min",
    [9855] = "Agenda: Devil Square em 15 min / Crywolf em 15 min",
    [9860] = "Agenda: Golden em 5 min",
    [9864] = "Agenda: Golden em 1 min",
    [9865] = "Agenda: Crywolf em 5 min",
    [9869] = "Agenda: Crywolf em 1 min",
    [9885] = "Agenda: Chaos Castle em 15 min",
    [9915] = "Agenda: Illusion Temple em 15 min",
    [9925] = "Agenda: Medusa em 15 min",
    [9935] = "Agenda: Medusa em 5 min",
    [9939] = "Agenda: Medusa em 1 min",
    [9945] = "Agenda: Blood Castle em 15 min",
    [9975] = "Agenda: Devil Square em 15 min",
    [10005] = "Agenda: Chaos Castle em 15 min",
    [10015] = "Agenda: Boss Battle em 15 min",
    [10029] = "Agenda: Boss Battle em 1 min",
    [10065] = "Agenda: Blood Castle em 15 min",
}
local grupos = {
    ["/eventos"] = {"bc","ds","cc","it"},
    ["/boss"] = {"red","golden","wizard","medusa"},
}
local presentes, registrados, silencioso = {}, {}, {}
-- Apenas nesta sessao. Sem premio, persistencia ou credito de missao.
local mapaArena, metaArena = 6, 25
local abates = {}
local total = 0
-- B9 MASTER INICIO
-- Arquivo compartilhado pelos dois mundos; uma ficha ativa por vez.
-- Confirma no disco se a build habilitou a biblioteca de arquivos.
local function confirmarPastaMaster()
    local f=assert(io.open("../../Hard/Dados/PontosMaster/inicio.log","ab"))
    assert(f:write("B9-MASTER-CLASSE\n"))
    assert(f:close())
end
if not pcall(confirmarPastaMaster) then
    pcall(LogAdd,1,"MU B9 - Falha na pasta PontosMaster")
end
local bonusVistos, bonusFalhas = {}, {}
-- Class e a familia Lua (0..14); DBClass inclui evolucoes.
local codigosMaster={[0]="DW","DK","FE","MG","DL","SU","RF","GL","RW","SL","GC","KM","LM","IK","AL"}
local taxasMaster
local function taxaMaster(classe)
    local codigo=assert(codigosMaster[classe])
    if not taxasMaster then
        local arq=assert(io.open("DATA/GameServerInfo - Common.dat","rb"))
        local texto=arq:read("*a")
        arq:close()
        local taxas={}
        for linha in assert(texto):gmatch("[^\r\n]+") do
            local sigla,valor=linha:match("^%s*(%u%u)LevelUpPoint%s*=%s*(%d+)%s*$")
            if sigla then
                assert(not taxas[sigla])
                taxas[sigla]=tonumber(valor)
            end
        end
        taxasMaster=taxas
    end
    local valor=taxasMaster[codigo]
    assert(valor and valor>0 and valor<=65000)
    return valor
end
local function bonusMaster(index)
    if not gObjIsConnectedGP(index) or distribuindo[index] then return end
    local p=GetUser(index)
    if not p or p.Index~=index or p.Type~=1 or p.Level~=400 or p.LoadMasterLevel~=1 then return end
    local m=numero(p.MasterLevel)
    if m==0 or m>1300 then return end
    local a,c,r=numero(p.AccountIndex),numero(p.CharacterIndex),numero(p.Reset)
    if a<1 or c<1 or a>9007199254740991 or c>9007199254740991 then return end
    local id=string.format("%d-%d-%d",a,c,r)
    local visto=bonusVistos[index]
    if visto and visto.id==id and visto.nivel>=m then return end
    local livres=numero(p.LevelUpPoint)
    local taxa=taxaMaster(numero(p.Class))
    local f=assert(io.open("../../Hard/Dados/PontosMaster/"..id..".txt","a+b"))
    local ok,delta=pcall(function()
        local tamanho=assert(f:seek("end"))
        local ultimo=0
        if tamanho>0 then
            assert(tamanho%5==0 and tamanho<=6500)
            assert(f:seek("end",-5))
            ultimo=tonumber(assert(f:read(5)):match("^(%d%d%d%d)\n$"))
            assert(ultimo and ultimo>0 and ultimo<=1300)
        end
        if m<=ultimo then return 0 end
        local pontos=(m-ultimo)*taxa
        assert(livres<=2147483647-pontos)
        assert(f:seek("end")==tamanho)
        assert(f:write(string.format("%04d\n",m)))
        assert(f:flush())
        return pontos
    end)
    local fechado=f:close()
    assert(ok and fechado)
    bonusVistos[index]={id=id,nivel=m}
    if delta==0 then return end
    p.LevelUpPoint=livres+delta
    assert(p.LevelUpPoint==livres+delta)
    UserInfoSend(index)
    pcall(enviar,index,string.format("+%d pontos de atributos | Nivel %d | Livres: %d",delta,400+m,p.LevelUpPoint))
end
local function conferirBonus()
    for i in pairs(presentes) do
        if not pcall(bonusMaster,i) and not bonusFalhas[i] then
            bonusFalhas[i]=true
            pcall(LogAdd,1,"MU B9 - Conferir pontos Master, indice "..tostring(i))
        end
    end
end
-- B9 MASTER FIM
local function entrar(index)
    if index ~= nil and not presentes[index] then
        presentes[index] = true
        abates[index] = 0
        total = total + 1
    end
end
local function sair(index)
    if index == nil then return end
    ultimo[index], ultimaAcao[index], distribuindo[index], silencioso[index] = nil, nil, nil, nil
    abates[index] = nil
    pendencias[index],medidas[index]=nil,nil
    if presentes[index] then
        bonusVistos[index],bonusFalhas[index]=nil,nil
        presentes[index] = nil
        total = total - 1
    end
end
-- O exemplo da API inverte os dois argumentos em relacao a referencia.
-- Confirme os tipos para ignorar invocacoes, combate entre jogadores e NPCs.
local function contarArena(a,b)
    if not presentes[a] then a,b=b,a end
    if not presentes[a] or not OBJECT_USER_RANGE(a) or not OBJECT_MONSTER_RANGE(b) then return end
    if not gObjIsConnectedGP(a) then return end
    local p=GetUser(a)
    if not p or p.Type~=1 or p.Map~=mapaArena or p.Live~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then return end
    local alvo=GetUser(b)
    if not alvo or alvo.Type~=2 or alvo.Map~=mapaArena then return end
    abates[a]=abates[a]+1
    if abates[a]==metaArena then
        enviar(a,string.format("Arena | %d abates nesta sessao. Consulte /recompensa.",metaArena))
    end
end
local erroArena=false
local function aoAbater(a,b)
    if erroArena or total==0 or (not presentes[a] and not presentes[b]) then return end
    if not pcall(contarArena,a,b) then
        erroArena=true
        pcall(LogAdd,1,"MU B9 - Contagem da Arena indisponivel neste mundo.")
    end
end
-- Joias avulsas em Item/Item.xml. Pacotes e bau ficam fora da consulta.
-- Publicacao sob demanda. Nenhum valor do chat e usado como nome de arquivo.
-- O portal valida novamente os dois indices no SQL. Nenhum dado serve de credito.
local function publicarJoias(index,contagens)
    if not gObjIsConnectedGP(index) then return false end
    local p=GetUser(index)
    if not p or p.Type~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then return false end
    local a,c=numero(p.AccountIndex),numero(p.CharacterIndex)
    if a<=0 or c<=0 or a>9007199254740991 or c>9007199254740991 then return false end
    for _,q in ipairs(contagens) do if q>2147483647 then return false end end
    local chave=string.format("%d-%d",a,c)
    local linha="J1|"..chave.."|"..string.format("%d",os.time()).."|"..table.concat(contagens,"|").."|fim"
    local arq=io.open("../../Hard/Dados/Joias/"..chave..".txt","wb")
    if not arq then return false end
    local ok,result=pcall(arq.write,arq,linha)
    local fechou=arq:close()
    return ok and result and fechou
end
local function consultarJoias(index,painel)
    local function qtd(secao,id)
        return numero(InventoryGetItemCount(index,GET_ITEM(secao,id),-1))
    end
    local chaos,bless,soul,life=qtd(12,15),qtd(14,13),qtd(14,14),qtd(14,16)
    local creation,guardian,harmony=qtd(14,22),qtd(14,31),qtd(14,42)
    enviar(index,string.format("Joias avulsas na mochila | Chaos %d | Bless %d | Soul %d | Life %d",chaos,bless,soul,life))
    enviar(index,string.format("Creation %d | Guardian %d | Harmony %d",creation,guardian,harmony))
    if painel then
        local ok,salvo=pcall(publicarJoias,index,{chaos,bless,soul,life,creation,guardian,harmony})
        enviar(index,ok and salvo and "Contagem enviada ao portal por 10 min. Abra Minha conta > Joias e atualize." or
            "Painel indisponivel. A contagem acima e da mochila.")
    end
end
local function agenda(index, nome, arg)
    local chaves = grupos[nome]
    local opcao = string.lower((tostring(arg or ""):match("^%s*(.-)%s*$")))
    for _, chave in ipairs(chaves) do
        if opcao == chave then
            local titulo, horas = horarios[chave]:match("^([^|]+)|(.+)$")
            enviar(index, titulo .. " - horarios previstos (Brasilia)")
            enviar(index, horas)
            return
        end
    end
    enviar(index, "Use " .. nome .. " " .. chaves[1] .. " ou troque o codigo:")
    for i=1,#chaves,2 do
        local a,b = chaves[i],chaves[i+1]
        enviar(index, a .. " = " .. horarios[a]:match("^[^|]+") .. " | " .. b .. " = " .. horarios[b]:match("^[^|]+"))
    end
end
local dicas = {
    pontos = {"Use /pontos 1000 para calcular o custo antes de distribuir.",
        "Atributos: /f /a /v /e. Apenas Dark Lord usa /c. Exemplo: /a 1000.",
        "No portal, Atributos divide os pontos por pesos e mostra o custo total."},
    banco = {"Use /banco ou /bau para consultar o saldo. Guarde e retire Zen pelo bau do jogo.",
        "No portal, abra Baus e lojas para consultar os saldos salvos."},
    mercado = {"Portal MU > Mercado > Meus anuncios. Confira os precos na loja do jogo.",
        "Loja offline com /offstore. Para joias, abra Central Hard > Marketplace no portal."},
    joias = {"Use /joias para ver a mochila. /joias painel envia a contagem ao portal por 10 min.",
        "No portal, abra Central Hard > Banco de joias. Confira os lotes liberados."},
    recompensa = {"Use /recompensa para ver os abates na Arena nesta sessao.",
        "Veja o Gremory Case no jogo e Central Hard > Recompensas no portal."},
    participar = {"Use /participar bc, ds, cc ou it para consultar um evento.",
        "Use /participar desafio no mundo normal para o quiz, a conta ou a palavra da vez."},
    reset = {"Use /resetinfo para consultar o proximo custo e os niveis que faltam.",
        "Portal > Central Hard > Reset. Escolha manual ou automatico e confirme o custo."},
    treino = {"Use /treino auto ou /treino Lorencia. Use /treino Arena 2 para outro grupo.",
        "Use /treino iniciar e /treino medir para consultar XP, Zen e atividade na Arena."},
}
-- Usar o relogio do servidor somente quando estiver alinhado a Brasilia.
local function brasilia()
    if not os or type(os.date)~="function" or type(os.time)~="function" then return nil end
    local t=os.time()
    local localidade=os.date("*t",t)
    local sp=os.date("!*t",t-10800)
    if not localidade or not sp or localidade.hour~=sp.hour or localidade.yday~=sp.yday or localidade.min~=sp.min then return nil end
    return sp, math.floor(t/60)
end
-- B9DESAFIOS 49074886766C83CFA80482A8C040660ABDA75E3A67AC528C7094EB76FF01CEE3
-- Inserido em B9Consultas pelo gerador. Nenhum acesso ao inventario ou a moedas.
local desafios = (function()
    local inicio,duracao,codigo,ativo=12,30,20,true
    local titulos={"Quiz","Calculo","Palavra embaralhada"}
    local banco={
        {"Qual o nivel total maximo do Hard?","1700"},
        {"Qual mapa de neve comeca com D?","devias"},
        {"Qual joia da maquina de Noria comeca com C e termina com S?","chaos"},
        {"Qual a moeda usada no comando /move?","zen"},
        {"Qual cidade inicial comeca com L e termina com a letra A?","lorencia"},
        {"Qual e o numero do mapa da Arena?","6"},
        {"Qual plano acima de Ouro da 320x de XP?","diamante"},
        {"Que mapa aquatico comeca com A e termina com S?","atlans"},
        {"Qual joia em ingles comeca com S, termina com L e tem quatro letras?","soul"},
        {"Complete o nome do evento Blood ...","castle"},
        {"Que cidade das elfas comeca com N?","noria"},
        {"Quanto vale o multiplicador de XP Free? Envie apenas o numero.","10"},
        {"Complete o nome do evento Devil ...","square"}
    }
    local palavras={"lorencia","devias","noria","atlans","icarus","tarkan","arena","chaos","kundun","diamante","kalima","dungeon","medusa","gremory","devil","soul","bless"}
    local function enunciado(tipo,semente)
        if tipo==1 then
            local dados=banco[semente%#banco+1]
            return dados[1],dados[2]
        elseif tipo==2 then
            local a=2+semente%13
            local b=2+math.floor(semente/7)%16
            local c=1+math.floor(semente/17)%40
            return string.format("(%d x %d) + %d = ?",a,b,c),tostring(a*b+c)
        end
        local palavra=palavras[semente%#palavras+1]
        local letras={}
        for i=1,#palavra do letras[i]=palavra:sub(i,i) end
        local v=semente
        for i=#letras,2,-1 do
            v=(v*197+31)%65521
            local j=1+v%i
            letras[i],letras[j]=letras[j],letras[i]
        end
        if table.concat(letras)==palavra then letras[1],letras[2]=letras[2],letras[1] end
        return "Ordene as letras: "..string.upper(table.concat(letras," ")),palavra
    end
    local function mundoCorreto()
        if not ativo then return false end
        local f=io.open("DATA/GameServerInfo - Common.dat","rb")
        if not f then return false end
        local texto=f:read("*a")
        f:close()
        return texto and tonumber(("\n"..texto):match("\n[ \t]*ServerCode[ \t]*=[ \t]*(%d+)[ \t]*[\r\n]"))==codigo
    end
    local ok,normal=pcall(mundoCorreto)
    normal=ok and normal
    local function rodada(t)
        if not normal or not t or t.min<inicio or t.min>=inicio+duracao then return nil end
        local tipo=t.hour%3+1
        local chave=string.format("%04d%02d%02d%02d",t.year,t.month,t.day,t.hour)
        local pergunta,resposta=enunciado(tipo,(t.year*366+t.yday)*24+t.hour)
        return {id=chave,pergunta=pergunta,resposta=resposta,nome=titulos[tipo],
            caminho="../../Hard/Dados/Desafios/"..chave..".txt"}
    end
    local function ler(f,r)
        local tamanho=f:seek("end")
        if not tamanho or tamanho>65536 or not f:seek("set",0) then return nil end
        local txt=f:read("*a")
        if not txt or #txt~=tamanho or (#txt>0 and txt:sub(-1)~="\n") then return nil end
        local respostas,ganhou={},false
        for linha in txt:gmatch("([^\n]*)\n") do
            local hora,a,c,s=linha:match("^R1|(%d+)|([1-9]%d*)|([1-9]%d*)|([01])|fim$")
            if hora~=r.id or #a>16 or #c>16 or respostas[a] or ganhou then return nil end
            respostas[a]=s
            ganhou=s=="1"
        end
        return respostas,ganhou
    end
    local function registrar(r,a,c,resultado)
        local f=io.open(r.caminho,"a+b")
        if not f then return "falha" end
        local salvo,estado=pcall(function()
            local respostas,encerrado=ler(f,r)
            if not respostas then return "falha" end
            if respostas[a] then return respostas[a]=="1" and "venceu" or "repetido" end
            if encerrado then return "encerrado" end
            if not resultado then return "aberto" end
            local linha="R1|"..r.id.."|"..a.."|"..c.."|"..resultado.."|fim\n"
            local finais=f:seek("end")
            if not finais or finais+#linha>65536 or not f:write(linha) or not f:flush() then return "falha" end
            local conferido=ler(f,r)
            if not conferido or conferido[a]~=resultado then return "falha" end
            return resultado=="1" and "campeao" or "errou"
        end)
        if not f:close() or not salvo then return "falha" end
        return estado
    end
    local mensagens={
        falha="Registro indisponivel. Confira seu historico no portal.",
        repetido="Sua conta ja respondeu nesta rodada. Aguarde a proxima hora.",
        venceu="Sua conta venceu esta rodada. Confira sua medalha no portal.",
        encerrado="Ja temos um vencedor. A proxima rodada comeca na hora seguinte.",
        campeao="Resposta correta! Sua conta ganhou uma medalha. Veja Desafios no portal.",
        errou="Resposta incorreta. Uma tentativa por conta. Tente na proxima hora."
    }
    local function comando(index,pedido)
        if not normal then return enviar(index,"Desafios disponiveis apenas no mundo normal com o modulo ativo.") end
        local t=brasilia()
        if not t then return enviar(index,"Relogio indisponivel. Confira a agenda no portal.") end
        local r=rodada(t)
        if not r then
            local hora=(t.hour+(t.min<inicio and 0 or 1))%24
            return enviar(index,string.format("%s as %02d:%02d. Use /participar desafio nesse horario.",titulos[hora%3+1],hora,inicio))
        end
        local p=GetUser(index)
        if not p or not gObjIsConnectedGP(index) or p.Type~=1 or p.Live~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then
            return enviar(index,"Participe com um personagem conectado e vivo.")
        end
        local a,c=numero(p.AccountIndex),numero(p.CharacterIndex)
        if a<1 or c<1 or a>9007199254740991 or c>9007199254740991 then return enviar(index,mensagens.falha) end
        local resp=pedido:match("^resposta%s+([a-z0-9]+)$")
        if pedido~="desafio" and (not resp or #resp>16) then return enviar(index,"Use /participar resposta seguido de uma palavra ou numero.") end
        local estado=registrar(r,string.format("%d",a),string.format("%d",c),resp and (resp==r.resposta and "1" or "0"))
        if estado=="aberto" then
            enviar(index,r.nome.." | "..r.pergunta)
            return enviar(index,"Use /participar resposta SEUVALOR. Uma tentativa por conta. Premio: medalha no portal.")
        end
        enviar(index,mensagens[estado])
        if estado=="campeao" then
            pcall(LogAdd,3,"MU B9 - Desafio concluido "..r.id)
            for outro in pairs(presentes) do
                if outro~=index and not silencioso[outro] then
                    pcall(function() if gObjIsConnectedGP(outro) then enviar(outro,r.nome.." encerrado com um vencedor!") end end)
                end
            end
        end
    end
    local function aviso(t)
        local r=rodada(t)
        if r and t.min==inicio then
            pcall(LogAdd,3,"MU B9 - Desafio aberto "..r.id)
            return r.nome.." | "..r.pergunta.." /participar resposta VALOR"
        end
    end
    if normal then pcall(LogAdd,3,"MU B9 - Desafios ativos no mundo normal") end
    return {comando=comando,aviso=aviso}
end)()

local function proximaHora(index,nome)
    local agora=brasilia()
    if not agora then return enviar(index,"Relogio indisponivel. Consulte a agenda no portal.") end
    local minutos=agora.hour*60+agora.min
    local ordem={}
    for _,chave in ipairs(grupos[nome]) do
        local titulo, horas=horarios[chave]:match("^([^|]+)|(.+)$")
        local proximos, hora=1441,nil
        for hh,mm in string.gmatch(horas,"(%d%d):(%d%d)") do
            local falta=(tonumber(hh)*60+tonumber(mm)-minutos)%1440
            if falta<proximos then proximos=falta; hora=hh..":"..mm end
        end
        if hora then ordem[#ordem+1]={proximos,titulo,hora} end
    end
    table.sort(ordem,function(a,b) return a[1]<b[1] or (a[1]==b[1] and a[2]<b[2]) end)
    for _,item in ipairs(ordem) do
        enviar(index, item[2].." previsto "..(minutos+item[1]>=1440 and "amanha " or "hoje ")..item[3].." (servidor)")
    end
end
local function sugerirTreino(index,busca)
    local nome, indice=busca:match("^(.-)%s+(%d+)$")
    local alvo=(nome or busca):gsub("%s+","")
    local pos=tonumber(indice or "1")
    if #busca>60 or not pos or pos<1 or pos>5000 then return enviar(index,"Exemplo: /treino Arena 2") end
    local escolhido,grupo,melhor
    local p=GetUser(index)
    if not p then return end
    local nivel=numero(p.Level)+numero(p.MasterLevel)
    local zen=numero(p.Money)
    for _,mapa in ipairs(treinos) do
        if alvo=="auto" then
            if mapa[2]<=nivel and mapa[3]<=zen then
                for j,spot in ipairs(mapa[4]) do
                    local diferenca=math.abs(nivel-spot[2])
                    if not melhor or diferenca<melhor or (melhor==diferenca and mapa[3]<escolhido[3]) then
                        escolhido,grupo,melhor=mapa,j,diferenca
                    end
                end
            end
        elseif alvo==mapa[1]:lower():gsub("%s+","") then
            escolhido,grupo=mapa,pos
            break
        end
    end
    if not escolhido then return enviar(index,"Sem grupo para a busca. Use /treino auto ou veja os mapas no Atlas.") end
    local pontos=escolhido[4]
    if not pontos[grupo] then return enviar(index,"Escolha um grupo entre 1 e "..#pontos..".") end
    local spot=pontos[grupo]
    enviar(index,string.format("/move %s | Nivel %d | %d Zen",escolhido[1],escolhido[2],escolhido[3]))
    enviar(index,string.format("Grupo %d/%d | %s nv. %d | X %d Y %d",grupo,#pontos,spot[1],spot[2],spot[3],spot[4]))
    if nivel<escolhido[2] or zen<escolhido[3] then
        enviar(index,string.format("Faltam %d niveis e %d Zen.",math.max(0,escolhido[2]-nivel),math.max(0,escolhido[3]-zen)))
    else
        enviar(index,"Centro aproximado. Verifique o acesso e a dificuldade antes de viajar.")
    end
end
-- Servicos com orcamento individual. Apenas a confirmacao explicita altera a ficha.
local pkPorNivel=2000000
local function ativoAgora(index,p)
    return p and gObjIsConnectedGP(index) and p.Type==1 and p.Live==1 and p.Teleport==0 and p.DieRegen==0
        and p.MapServerMoveRequest==0 and p.MapServerMoveQuit==0 and p.Transaction==0
        and p.PShopOpen==0 and p.PShopTransaction==0 and p.AttackCustomOffline==0 and p.PShopCustomOffline==0
        and p.AccountIndex and numero(p.AccountIndex)>0 and p.CharacterIndex and numero(p.CharacterIndex)>0
        and p.Class and numero(p.Class)<15 and faixas[numero(p.AccountLevel)]~=nil
end
local function preparar(index,p,tipo,taxa,mudar)
    pendencias[index]=nil
    if not ativoAgora(index,p) then return enviar(index,"Feche a loja e as trocas e aguarde o fim do movimento.") end
    local saldo=numero(p.Money)
    if taxa<1 or taxa>2147483647 or saldo>2147483647 then error("valor") end
    if taxa>saldo then return enviar(index,"Zen insuficiente para confirmar.") end
    local base={}
    for k in pairs(mudar) do base[k]=numero(p[k]) end
    pendencias[index]={a=p.AccountIndex,c=p.CharacterIndex,classe=p.Class,quando=GetTickCount(),tipo=tipo,
        antes=base,novo=mudar,taxa=taxa}
    enviar(index,string.format("Para gastar %d Zen use %s confirmar em ate 30 s.",taxa,tipo))
end
local function pk(index,pedido)
    pendencias[index]=nil
    if pedido~="" then return enviar(index,"Use /pkclear para calcular a taxa de limpeza de PK.") end
    local p=GetUser(index)
    local nivel=numero(p.PKLevel)
    if nivel<=3 then return enviar(index,"Seu personagem nao tem PK para limpar.") end
    if nivel>6 or numero(p.PKCount)>2147483647 or numero(p.PKTime)>2147483647 then error("pk") end
    local taxa=(nivel-3)*pkPorNivel
    enviar(index,string.format("PK %d para 3 | %d Zen por nivel | Custo %d Zen",nivel,pkPorNivel,taxa))
    preparar(index,p,"/pkclear",taxa,{PKLevel=3,PKCount=0,PKTime=0})
end
local function confirmar(index,tipo)
    local acao=pendencias[index]
    pendencias[index]=nil
    local p=GetUser(index)
    if not acao or acao.tipo~=tipo or (GetTickCount()-acao.quando)%4294967296>30000 or
       not ativoAgora(index,p) or p.AccountIndex~=acao.a or p.CharacterIndex~=acao.c or p.Class~=acao.classe then
        return enviar(index,"Sem previsao valida. Consulte o preco novamente.")
    end
    local function igual(campos)
        for k,v in pairs(campos) do if p[k]~=v then return false end end
        return true
    end
    -- O cronometro cai enquanto o jogador digita. Preserve o valor real para uma eventual reversao.
    if tipo=="/pkclear" and numero(p.PKTime)<=acao.antes.PKTime then acao.antes.PKTime=p.PKTime end
    if not igual(acao.antes) then return enviar(index,"A ficha mudou. Consulte o preco novamente.") end
    local zen=numero(p.Money)
    if zen>2147483647 or zen<acao.taxa then return enviar(index,"Zen insuficiente ou saldo fora da faixa.") end
    local function sincronizar(campos)
        if tipo=="/pkclear" then
            if PKLevelSend(index,campos.PKLevel)~=true then error("pk") end
        elseif UserCalcAttribute(index)~=true then error("recalculo") end
        if UserInfoSend(index)~=true then error("cliente") end
    end
    local gravado=pcall(function()
        for k,v in pairs(acao.novo) do p[k]=v end
        if not igual(acao.novo) or not gObjCharacterReduceZen(p,acao.taxa) then error("execucao") end
        sincronizar(acao.novo)
        if not igual(acao.novo) or p.Money~=zen-acao.taxa then error("divergencia") end
    end)
    if not gravado then
        for k,v in pairs(acao.antes) do pcall(function() if p[k]~=v then p[k]=v end end) end
        pcall(function() if p.Money~=zen then gObjCharacterSetZen(p,zen) end end)
        pcall(sincronizar,acao.antes)
        if not igual(acao.antes) or p.Money~=zen then
            distribuindo[index]="bloqueado"
            pcall(LogAdd,1,"MU B9 - Conferir recuperacao de "..tipo)
            return enviar(index,"Operacao bloqueada. Avise o administrador.")
        end
        return enviar(index,"Operacao cancelada. Atributos, PK e Zen preservados.")
    end
    pcall(LogAdd,3,"MU B9 - Servico confirmado "..tipo)
    pcall(enviar,index,string.format("%s concluido. Custo de %d Zen.",tipo,acao.taxa))
end
local function servico(index,code,arg)
    if distribuindo[index] then return end
    local agora=GetTickCount()
    if ultimaAcao[index] and (agora-ultimaAcao[index])%4294967296<1000 then return enviar(index,"Aguarde 1 segundo e tente novamente.") end
    ultimaAcao[index]=agora
    distribuindo[index]=true
    local tipo=code==8 and "/pkclear" or "/autostat"
    local pedido=string.lower((tostring(arg or ""):match("^%s*(.-)%s*$")))
    local ok
    if pedido=="confirmar" then ok=pcall(confirmar,index,tipo)
    else ok=pcall(pk,index,pedido) end
    if distribuindo[index]==true then distribuindo[index]=nil end
    if not ok then pcall(enviar,index,"Servico indisponivel no momento.") end
end

-- Previa sem debito. A aplicacao exige confirmar o mesmo orcamento.
local function simularPesos(index,pedido)
    pendencias[index]=nil
    local instrucao="Use /autostat 2 3 1 4 0 para ver o preco e a divisao dos pontos por peso."
    if #pedido>35 then return enviar(index,instrucao) end
    local w, soma = {}, 0
    for parte in pedido:gmatch("%S+") do
        local peso=#parte<=5 and parte:match("^%d+$") and tonumber(parte)
        if not peso or peso>65000 or #w>=5 then return enviar(index,instrucao) end
        w[#w+1]=peso
        soma=soma+peso
    end
    if #w~=5 or soma==0 then return enviar(index,instrucao) end
    local p=GetUser(index)
    local classe=numero(p.Class)
    if classe>14 then return enviar(index,"Classe indisponivel.") end
    if classe~=4 and w[5]>0 then return enviar(index,"Use zero no ultimo peso. Comando e exclusivo do Dark Lord.") end
    local pontos=numero(p.LevelUpPoint)
    if pontos==0 then return enviar(index,"Sem pontos livres para simular.") end
    if pontos>65000*(classe==4 and 5 or 4) then return enviar(index,"Pontos acima da capacidade da classe.") end
    local qtd,ordem,restam={},{},pontos
    for i=1,5 do
        qtd[i]=math.floor(pontos*w[i]/soma)
        restam=restam-qtd[i]
        ordem[i]={i,(pontos*w[i])%soma}
    end
    table.sort(ordem,function(a,b) return a[2]>b[2] or (a[2]==b[2] and a[1]<b[1]) end)
    for j=1,restam do
        local i=ordem[j][1]
        qtd[i]=qtd[i]+1
    end
    local taxa,plano=0,{}
    for i=1,5 do
        if qtd[i]>0 then
            if qtd[i]+numero(p[atributos[i]])>65000 then
                return enviar(index,"Limite de 65000 excedido em "..curtos[i]..". Ajuste os pesos.")
            end
            taxa=taxa+custoBase+custoPonto*qtd[i]
            plano[#plano+1]=curtos[i].." "..qtd[i]
        end
    end
    enviar(index,"Simulacao: "..table.concat(plano," | "))
    enviar(index,string.format("Custo total %d Zen. Faltam %d Zen. Nada foi aplicado.",taxa,math.max(0,taxa-numero(p.Money))))
    local novo={LevelUpPoint=0}
    for i=1,5 do if qtd[i]>0 then novo[atributos[i]]=p[atributos[i]]+qtd[i] end end
    preparar(index,p,"/autostat",taxa,novo)
end
-- Delta do saldo observado. Inclui compras e gastos ocorridos durante a medicao.
-- Conta apenas chamadas que chegam ao evento Lua durante uma medicao.
-- O evento nao confirma dano. A decisao de uso continua com o jogo.
local function observarMagia(index,skill)
    local base=medidas[index]
    if base and base.mapa==mapaArena and type(skill)=="number" and skill>=0 and skill<=65535 and skill%1==0 then
        base.usos=base.usos+1
        base.ultima=skill
    end
    return true
end
local function medirTreino(index,pedido,agora)
    if pedido=="cancelar" then
        medidas[index]=nil
        return enviar(index,"Medicao encerrada.")
    end
    local p=GetUser(index)
    if not p or p.Live~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then
        medidas[index]=nil
        return enviar(index,"Medicao somente em uma sessao ativa.")
    end
    local atual={tick=agora,al=numero(p.AccountLevel),mapa=numero(p.Map),zen=numero(p.Money),nivel=numero(p.Level),
        mestre=numero(p.MasterLevel),xp=numero(p.Experience),xpM=numero(p.MasterExperience),reset=numero(p.Reset),
        abates=abates[index] or 0,usos=0}
    local base=medidas[index]
    if not base or pedido=="iniciar" then
        medidas[index]=atual
        return enviar(index,string.format("Medicao iniciada no mapa %d. Use /treino medir para consultar ou /treino cancelar.",atual.mapa))
    end
    local segundos=math.floor(((agora-base.tick)%4294967296)/1000)
    if segundos<1 then return end
    if segundos>86400 or base.al~=atual.al or base.mapa~=atual.mapa or base.reset~=atual.reset then
        medidas[index]=nil
        return enviar(index,"Faixa, mapa, reset ou prazo mudou. Reinicie com /treino iniciar.")
    end
    local saldo=atual.zen-base.zen
    enviar(index,string.format("Mapa %d | %d s | Zen liquido %+d | Projecao/h %+.0f",base.mapa,segundos,saldo,saldo*3600/segundos))
    if base.nivel~=atual.nivel or base.mestre~=atual.mestre or atual.xp<base.xp or atual.xpM<base.xpM then
        enviar(index,"Mudanca de nivel ou de base de XP. Reinicie com /treino iniciar para medir a XP.")
    else
        enviar(index,string.format("XP normal +%d | XP Master +%d | AL%d",atual.xp-base.xp,atual.xpM-base.xpM,atual.al))
    end
    if base.mapa==mapaArena then
        if not erroArena then enviar(index,string.format("Arena: %d abates no intervalo.",atual.abates-base.abates)) end
        if base.ultima then
            enviar(index,string.format("Habilidades observadas: %d | Ultimo ID: %d | Nao confirma dano.",base.usos,base.ultima))
        else
            enviar(index,"Sem registro de habilidades no Lua. O jogo pode nao enviar esse evento.")
        end
    end
    enviar(index,"Variacao da mochila inclui gastos e trocas. Use /treino iniciar para recomecar.")
end
local function consultar(index, nome, arg)
    local agora = GetTickCount()
    if ultimo[index] and (agora - ultimo[index]) % 4294967296 < 1000 then return end
    ultimo[index] = agora
    local pedido=string.lower((tostring(arg or ""):match("^%s*(.-)%s*$")))
    if nome=="/joias" and pedido=="espaco" then
        local vagas=numero(InventoryGetFreeSlotCount(index))
        local cabe=InventoryCheckSpaceByItem(index,GET_ITEM(14,13))
        if type(cabe)~="boolean" then error("espaco") end
        enviar(index,string.format("Mochila: %d casas livres. Espaco para uma Bless: %s.",vagas,cabe and "sim" or "nao"))
        return enviar(index,"Confira as pilhas no jogo. Para guardar ou retirar joias, use o bau nativo.")
    end
    if nome=="/joias" and pedido=="painel" then return consultarJoias(index,true) end
    if nome=="/autostat" then return simularPesos(index,pedido) end
    if nome=="/autoreset" then
        enviar(index,"Portal > Central Hard > Reset. Escolha automatico e confirme o custo em Zen.")
        return enviar(index,"Exige validacao e 2 min desconectado, sem loja ou ataque offline. Chat apenas orienta.")
    end
    if nome=="/eventos" and (pedido=="off" or pedido=="on") then
        silencioso[index]=pedido=="off" or nil
        return enviar(index,silencioso[index] and "Lembretes B9 pausados nesta sessao. Use /eventos on." or "Lembretes B9 ativos.")
    end
    if grupos[nome] and pedido=="agora" then return proximaHora(index,nome) end
    if grupos[nome] then return agenda(index,nome,arg) end
    if nome=="/participar" then
        if pedido=="desafio" or pedido=="resposta" or pedido:match("^resposta%s") then
            return desafios.comando(index,pedido)
        end
        if pedido=="" then
            for _,texto in ipairs(dicas.participar) do enviar(index,texto) end
        elseif pedido=="agora" then
            proximaHora(index,"/eventos")
        else
            agenda(index,"/eventos",pedido)
            enviar(index,"Entre pelo acesso do evento no jogo. A consulta nao faz inscricao.")
        end
        return
    end
    if nome=="/treino" and (pedido=="medir" or pedido=="iniciar" or pedido=="cancelar") then return medirTreino(index,pedido,agora) end
    if nome=="/treino" and pedido~="" then return sugerirTreino(index,pedido) end
    if nome=="/ajuda" and pedido~="" then
        local linhas=dicas[pedido]
        if linhas then
            for _,texto in ipairs(linhas) do enviar(index,texto) end
        else
            enviar(index,"/ajuda pontos, banco, mercado, joias, recompensa, participar, reset ou treino")
        end
        return
    end
    if nome=="/pontos" and pedido~="" then
        local qtd=#pedido<=5 and pedido:match("^%d+$") and tonumber(pedido)
        if not qtd or qtd<1 or qtd>65000 then return enviar(index,"Use /pontos ou /pontos 1000") end
        local p=GetUser(index)
        if not p then return end
        local valor=custoBase+custoPonto*qtd
        enviar(index,string.format("Previsao para um atributo: %d pontos por %d Zen.",qtd,valor))
        enviar(index,string.format("Faltam %d pontos e %d Zen. Limite por atributo: 65000.",
            math.max(0,qtd-numero(p.LevelUpPoint)),math.max(0,valor-numero(p.Money))))
        return
    end
    if arg ~= nil and tostring(arg):find("%S") then
        enviar(index, "Use apenas " .. nome)
        return
    end
    if nome == "/ajuda" then
        enviar(index, "Consultas: /status /pontos /zen /resetinfo /vip")
        enviar(index, "/online /rates /drop /chaos /eventos /boss")
        enviar(index, "/gp /ranking /treino auto | /ajuda pontos ou /ajuda temas")
        enviar(index, "/joias /banco /bau /mercado /recompensa /participar")
        enviar(index, "/autostat 2 3 1 4 0 e /pkclear mostram o preco antes de confirmar.")
        enviar(index, "/participar desafio | /joias espaco | /treino medir")
        return
    elseif nome == "/joias" then
        return consultarJoias(index)
    elseif nome == "/mercado" then
        for _,texto in ipairs(dicas.mercado) do enviar(index,texto) end
        return
    elseif nome == "/recompensa" then
        if erroArena or not presentes[index] then
            enviar(index,"Contagem da Arena indisponivel nesta sessao.")
        else
            enviar(index,string.format("Arena | %d abates nesta sessao | Meta de treino %d",abates[index],metaArena))
            enviar(index,"Contagem de treino sem premio. Zera ao sair ou trocar de mundo.")
        end
        enviar(index,dicas.recompensa[2])
        return
    elseif nome == "/ranking" then
        enviar(index, "No Portal MU, abra Rankings e escolha modalidade, periodo e classe.")
        return
    elseif nome == "/treino" then
        enviar(index, "Arena: nivel 50, 10000 Zen. Grupo de Ghost em X 67, Y 76.")
        enviar(index, "Use /move Arena. Para outro spot use /treino auto ou /treino Arena 2.")
        return
    elseif nome == "/online" then
        enviar(index, string.format("Personagens neste mundo desde a carga do modulo: %d", total))
        return
    end
    local p = GetUser(index)
    if not p then return end
    if nome == "/gp" then
        local al = numero(p.AccountLevel)
        local gp = valoresGP[al]
        if not gp then error("faixa ausente") end
        enviar(index, string.format("AL%d | %d GP por ciclo nativo. Sem GP no farm e loja offline.",al,gp))
        enviar(index, "Consulte o saldo em Minha conta no Portal MU.")
    elseif nome == "/rates" or nome == "/drop" or nome == "/chaos" then
        local al = numero(p.AccountLevel)
        local dados = campos[al]
        if not dados then error("faixa ausente") end
        if nome == "/rates" then
            enviar(index,string.format("AL%d | XP normal %d | Master %d | Evento %d | Quest %d",al,dados[1],dados[2],dados[3],dados[4]))
        elseif nome == "/drop" then
            enviar(index,string.format("AL%d | Indices de drop: itens %d, Zen %d. Nao sao porcentagens.",al,dados[5],dados[6]))
        else
            enviar(index,string.format("AL%d | Melhoria de item: bases 1 a 6, com ajuste da faixa",al))
            enviar(index,table.concat(dados," / ",7,12))
        end
    elseif nome == "/zen" then
        enviar(index, string.format("Mochila: %d Zen", numero(p.Money)))
    elseif nome == "/banco" or nome == "/bau" then
        enviar(index, string.format("Mochila: %d Zen | %d Ruud",numero(p.Money),numero(p.RuudMoney)))
        if p.LoadWarehouse==1 and p.WarehouseLock==0 then
            enviar(index,string.format("Bau %d carregado | %d Zen",numero(p.WarehouseNumber),numero(p.WarehouseMoney)))
        else
            enviar(index,"Abra e desbloqueie o bau no jogo ou consulte Baus e lojas no portal.")
        end
    elseif nome == "/pontos" then
        enviar(index, string.format("Pontos livres: %d", numero(p.LevelUpPoint)))
    elseif nome == "/vip" then
        local al = numero(p.AccountLevel)
        local plano = faixas[al]
        if not plano then error("faixa ausente") end
        enviar(index, string.format("Plano %s (AL%d) | Baus: %d | Farm offline: %d h",plano[1],al,plano[2],plano[3]))
        if al == 2 or al == 3 then
            local data = p.AccountExpireDate
            if type(data) == "string" and #data >= 8 and #data <= 24 and data:match("^[%d ./:%-]+$") then
                enviar(index,"Validade registrada: " .. data)
            else
                enviar(index,"Consulte o vencimento no painel da sua conta.")
            end
        end
    elseif nome == "/status" then
        local nivel, avancado = numero(p.Level), numero(p.MasterLevel)
        enviar(index, string.format("Nivel %d + %d = %d | Resets: %d", nivel, avancado, nivel+avancado, numero(p.Reset)))
    elseif nome == "/resetinfo" then
        local feitos = numero(p.Reset)
        if feitos >= 2147483647 then
            enviar(index, "Previsao indisponivel para este contador.")
            return
        end
        local prox = feitos+1
        local normal, avancado, saldo = numero(p.Level), numero(p.MasterLevel), numero(p.Money)
        if normal > meta or avancado > meta or saldo > 4294967295 then error("dados invalidos") end
        local faltam = math.max(0,meta-normal-avancado)
        for _, faixa in ipairs(custos) do
            if prox >= faixa[1] and prox <= faixa[2] then
                enviar(index, string.format("Previsao Hard: reset %d no nivel %d por %d Zen", prox, meta, faixa[3]))
                enviar(index, string.format("Faltam %d niveis e %d Zen da mochila.", faltam, math.max(0,faixa[3]-saldo)))
                if prox <= math.floor(2147483647/pontosPorReset) then
                    enviar(index, string.format("Pontos de reset projetados: %d (%d por reset).", prox*pontosPorReset, pontosPorReset))
                else
                    enviar(index, "Pontos projetados fora do limite de calculo.")
                end
                enviar(index, "Agende no portal em Central Hard > Reset. Exige validacao e 2 min desconectado.")
                return
            end
        end
        enviar(index, "Previsao indisponivel para este contador.")
    end
end
-- Duas grafias para cada atributo. O comando e consumido mesmo se houver falha.
-- Usa a mesma sessao do GS, sem conexao SQL, sem tocar em inventarios ou arvores.
local function registrarResultado(pos, motivo)
    local key="B9CMD "..anteriores[pos].." "..motivo
    if not registrados[key] then
        registrados[key]=true
        pcall(LogAdd,3,key)
    end
end
local function distribuir(index, pos, arg)
    local function informar(motivo,txt)
        registrarResultado(pos,motivo)
        return enviar(index,txt)
    end
    local agora = GetTickCount()
    if ultimaAcao[index] and (agora-ultimaAcao[index]) % 4294967296 < 1000 then return informar("intervalo","Aguarde 1 segundo para distribuir novamente.") end
    ultimaAcao[index] = agora
    local raw = type(arg)=="string" and #arg<=32 and arg:match("^%s*(%d+)%s*$")
    if not raw and type(arg)=="string" and #arg<=32 then
        local cmd,value=arg:match("^%s*(/%a+)%s+(%d+)%s*$")
        if cmd and (cmd:lower()==anteriores[pos] or cmd:lower()==curtos[pos]) then raw=value end
    end
    local n = raw and #raw<=5 and tonumber(raw)
    if not n or n<1 or n>65000 then
        return informar("formato","Use "..curtos[pos].." ou "..anteriores[pos].." e uma quantidade inteira de 1 a 65000.")
    end
    if not gObjIsConnectedGP(index) then return informar("conexao","Aguarde a conexao do personagem.") end
    local p = GetUser(index)
    if not p or p.Live~=1 or p.Teleport~=0 or p.DieRegen~=0 or p.MapServerMoveQuit~=0 or p.MapServerMoveRequest~=0 then
        return informar("movimento","Aguarde o personagem ficar ativo e terminar a troca de mapa.")
    end
    local classe, al = numero(p.Class), numero(p.AccountLevel)
    if classe>14 or not faixas[al] then return enviar(index,"Classe ou faixa indisponivel.") end
    if pos==5 and classe~=4 then return enviar(index,"Comando e exclusivo do Dark Lord.") end
    local campo = atributos[pos]
    local antes, livres, zen = numero(p[campo]), numero(p.LevelUpPoint), numero(p.Money)
    if n>livres then return informar("pontos",string.format("Pontos livres insuficientes. Voce tem %d e pediu %d.",livres,n)) end
    if n>65000-antes then return informar("limite","O limite por atributo e 65000.") end
    local taxa = custoBase + custoPonto*n
    if taxa<1 or taxa>2147483647 or zen>2147483647 then error("saldo fora do limite") end
    if taxa>zen then return informar("zen",string.format("Zen insuficiente. Custo: %d Zen. Saldo: %d.",taxa,zen)) end
    local function sincronizar()
        if UserCalcAttribute(index)~=true then error("recalculo") end
        if UserInfoSend(index)~=true then error("sincronizacao") end
    end
    -- Nenhum yield. Confirma os tres campos antes de liberar a chamada.
    local ok = pcall(function()
        p[campo]=antes+n
        p.LevelUpPoint=livres-n
        if p[campo]~=antes+n or p.LevelUpPoint~=livres-n then error("atributos") end
        if not gObjCharacterReduceZen(p,taxa) or p.Money~=zen-taxa then error("debito") end
        sincronizar()
        if p[campo]~=antes+n or p.LevelUpPoint~=livres-n or p.Money~=zen-taxa then error("divergencia") end
    end)
    if not ok then
        pcall(function() if p[campo]~=antes then p[campo]=antes end end)
        pcall(function() if p.LevelUpPoint~=livres then p.LevelUpPoint=livres end end)
        pcall(function() if p.Money~=zen then gObjCharacterSetZen(p,zen) end end)
        pcall(sincronizar)
        local restaurado = p[campo]==antes and p.LevelUpPoint==livres and p.Money==zen
        if not restaurado then
            distribuindo[index]="bloqueado"
            pcall(LogAdd,1,"MU B9 - Conferir recuperacao de atributos")
            return enviar(index,"Alteracao bloqueada. Avise o administrador para conferir seus pontos e Zen.")
        end
        return informar("revertido","Operacao cancelada. Seus pontos e Zen foram preservados.")
    end
    registrarResultado(pos,"aplicado")
    local labels={"Forca","Agilidade","Vitalidade","Energia","Comando"}
    pcall(enviar,index,string.format("%s +%d = %d | %d Zen | %d pontos livres",labels[pos],n,antes+n,taxa,livres-n))
end
local function onCommand(index, code, arg)
    if code==8 or (code==98 and type(arg)=="string" and string.lower(arg):match("^%s*confirmar%s*$")) then
        if not pcall(servico,index,code,arg) then pcall(enviar,index,"Servico indisponivel no momento.") end
        return 1
    end
    if code==12 or code==23 or code==65 then
        if code==12 and type(arg)=="string" and arg:lower():match("^%s*auto%s*$") then
            pcall(consultar,index,"/autoreset","")
            return 1
        end
        pcall(enviar,index,"Reset gratuito desligado. Agende em Central Hard > Reset no portal.")
        if code==12 then
            pcall(function()
                local ja=ultimo[index]
                consultar(index,"/resetinfo","")
                if ultimo[index]==ja then return end
                local p=GetUser(index)
                if p.LoadMasterLevel~=1 then return enviar(index,"Dados Master ainda sem confirmacao.") end
                if not ativoAgora(index,p) then return enviar(index,"Finalize a troca, a loja ou o modo offline antes de prosseguir.") end
                local m,e=CheckMasterLevel(p),CheckEnhanceLevel(p)
                if type(m)=="boolean" and type(e)=="boolean" then
                    enviar(index,"Etapas da ficha | Master: "..(m and "sim" or "nao").." | Enhance: "..(e and "sim" or "nao"))
                end
            end)
        end
        return 1
    end
    local pos
    if code>=3 and code<=7 then pos=code-2 elseif code>=84 and code<=88 then pos=code-83 end
    if pos then
        if distribuindo[index] then return 1 end
        registrarResultado(pos,"recebido")
        distribuindo[index]=true
        local ok=pcall(distribuir,index,pos,arg)
        if distribuindo[index]==true then distribuindo[index]=nil end
        if not ok then
            pcall(LogAdd,1,"MU B9 - Falha no comando de atributo "..curtos[pos])
            pcall(enviar,index,"Distribuicao indisponivel no momento.")
        end
        return 1
    end
    local nome = comandos[code]
    if not nome then return 0 end
    local ok = pcall(consultar, index, nome, arg)
    if not ok then pcall(enviar, index, "Consulta indisponivel no momento.") end
    -- Somente o codigo, sem nome, conta, parametros ou valores.
    local chave = (ok and "recebido" or "falha") .. " " .. nome
    if not registrados[chave] then
        registrados[chave] = true
        pcall(LogAdd,3,"MU B9 - Consulta " .. chave)
    end
    return 1
end
-- Um aviso por minuto e por personagem deste mundo. Sem disparar eventos ou premios.
local ultimoTick, ultimaJanela, falhaAgenda
local function avisar()
    local tick=GetTickCount()
    if ultimoTick and (tick-ultimoTick)%4294967296<3000 then return end
    ultimoTick=tick
    local agora, janela=brasilia()
    if not agora then
        if not falhaAgenda then
            falhaAgenda=true
            pcall(LogAdd,1,"MU B9 - Relogio local ou Lua indisponivel. Lembretes suspensos.")
        end
        return
    end
    -- Ignora o minuto de carga e deslocamentos regressivos do relogio.
    if not ultimaJanela then ultimaJanela=janela; return end
    if janela<=ultimaJanela then return end
    ultimaJanela=janela
    if total==0 then return end
    local minuto=agora.hour*60+agora.min
    local msg=avisosAgenda[(agora.wday-1)*1440+minuto]
    local desafio=desafios.aviso(agora)
    if not msg and not desafio then return end
    for index in pairs(presentes) do
        if not silencioso[index] then
            pcall(function()
                if gObjIsConnectedGP(index) then
                    if msg then enviar(index,msg) end
                    if desafio then enviar(index,desafio) end
                end
            end)
        end
    end
end
local function relogio()
    conferirBonus()
    local ok=pcall(avisar)
    if not ok and not falhaAgenda then
        falhaAgenda=true
        pcall(LogAdd,1,"MU B9 - Lembretes indisponiveis neste mundo.")
    end
end
BridgeFunctionAttach("OnTimerThread", relogio)
BridgeFunctionAttach("OnCommandManager", onCommand)
BridgeFunctionAttach("OnCharacterEntry", entrar)
BridgeFunctionAttach("OnCharacterClose", sair)
BridgeFunctionAttach("OnMonsterDie", aoAbater)
BridgeFunctionAttach("OnValidateSkillUse", observarMagia)
LogAdd(3, "MU B9 - Consultas de leitura registradas")
