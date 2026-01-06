#include <sourcemod>
#include <sdktools>
#include <cstrike>

#pragma semicolon 1
#pragma newdecls required

#define PLUGIN_VERSION "2.2"

// Цены в магазине
#define DRONE_PRICE 5000
#define GOD_PRICE 3000
#define SPEED_PRICE 2000
#define INVIS_PRICE 2500
#define GRAVITY_PRICE 1500
#define AWP_PRICE 4750
#define TELEPORT_PRICE 1000
#define RESPAWN_PRICE 3500

// Длительность эффектов (в секундах)
#define GOD_DURATION 10.0
#define SPEED_DURATION 15.0
#define INVIS_DURATION 10.0
#define GRAVITY_DURATION 20.0

public Plugin myinfo = 
{
    name = "Advanced Main Menu with Extended Shop",
    author = "RovoDev",
    description = "Главное меню с расширенным магазином и FPV дроном",
    version = PLUGIN_VERSION,
    url = ""
};

// Глобальные переменные
bool g_bFrozen[MAXPLAYERS + 1] = {false, ...};
bool g_bHasSavedPos[MAXPLAYERS + 1] = {false, ...};
bool g_bGodMode[MAXPLAYERS + 1] = {false, ...};
bool g_bNoClip[MAXPLAYERS + 1] = {false, ...};
bool g_bBhop[MAXPLAYERS + 1] = {false, ...};
bool g_bInfiniteAmmo[MAXPLAYERS + 1] = {false, ...};
bool g_bAutoRespawn[MAXPLAYERS + 1] = {false, ...};
bool g_bThirdPerson[MAXPLAYERS + 1] = {false, ...};
float g_fSavedPos[MAXPLAYERS + 1][3];
float g_fSavedAng[MAXPLAYERS + 1][3];
int g_iBeamSprite = -1;
int g_iHaloSprite = -1;

// Переменные для магазина и дронов
int g_iDroneCount[MAXPLAYERS + 1] = {0, ...};
int g_iDroneEntity[MAXPLAYERS + 1] = {-1, ...};
int g_iDroneTarget[MAXPLAYERS + 1] = {-1, ...};

// Переменные для временных эффектов
Handle g_hTempGodTimer[MAXPLAYERS + 1] = {null, ...};
Handle g_hTempSpeedTimer[MAXPLAYERS + 1] = {null, ...};
Handle g_hTempInvisTimer[MAXPLAYERS + 1] = {null, ...};
Handle g_hTempGravityTimer[MAXPLAYERS + 1] = {null, ...};
bool g_bTempGod[MAXPLAYERS + 1] = {false, ...};
bool g_bTempSpeed[MAXPLAYERS + 1] = {false, ...};
bool g_bTempInvis[MAXPLAYERS + 1] = {false, ...};
bool g_bTempGravity[MAXPLAYERS + 1] = {false, ...};

public void OnPluginStart()
{
    RegConsoleCmd("sm_menu", Command_MainMenu, "Открыть главное меню");
    RegConsoleCmd("sm_gun", Command_MainMenu, "Открыть главное меню");
    RegConsoleCmd("sm_shop", Command_ShopMenu, "Открыть магазин");
    
    RegAdminCmd("sm_adminmenu", Command_AdminMenu, ADMFLAG_GENERIC, "Открыть админ меню");
    
    HookEvent("player_death", Event_PlayerDeath);
    HookEvent("weapon_fire", Event_WeaponFire);
    
    CreateTimer(0.1, Timer_DroneUpdate, _, TIMER_REPEAT);
}

public void OnMapStart()
{
    g_iBeamSprite = PrecacheModel("materials/sprites/laserbeam.vmt");
    g_iHaloSprite = PrecacheModel("materials/sprites/halo01.vmt");
    PrecacheSound("weapons/hegrenade/explode3.wav");
}

public void OnClientDisconnect(int client)
{
    g_bHasSavedPos[client] = false;
    g_bGodMode[client] = false;
    g_bNoClip[client] = false;
    g_bBhop[client] = false;
    g_bInfiniteAmmo[client] = false;
    g_bAutoRespawn[client] = false;
    g_bFrozen[client] = false;
    g_bThirdPerson[client] = false;
    g_iDroneCount[client] = 0;
    g_iDroneTarget[client] = -1;
    
    // Очистка временных эффектов
    g_bTempGod[client] = false;
    g_bTempSpeed[client] = false;
    g_bTempInvis[client] = false;
    g_bTempGravity[client] = false;
    
    if(g_hTempGodTimer[client] != null)
    {
        KillTimer(g_hTempGodTimer[client]);
        g_hTempGodTimer[client] = null;
    }
    if(g_hTempSpeedTimer[client] != null)
    {
        KillTimer(g_hTempSpeedTimer[client]);
        g_hTempSpeedTimer[client] = null;
    }
    if(g_hTempInvisTimer[client] != null)
    {
        KillTimer(g_hTempInvisTimer[client]);
        g_hTempInvisTimer[client] = null;
    }
    if(g_hTempGravityTimer[client] != null)
    {
        KillTimer(g_hTempGravityTimer[client]);
        g_hTempGravityTimer[client] = null;
    }
    
    if(g_iDroneEntity[client] != -1 && IsValidEntity(g_iDroneEntity[client]))
    {
        AcceptEntityInput(g_iDroneEntity[client], "Kill");
        g_iDroneEntity[client] = -1;
    }
}

public Action Event_PlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
    int client = GetClientOfUserId(event.GetInt("userid"));
    
    if(g_bAutoRespawn[client] && IsValidClient(client))
    {
        CreateTimer(2.0, Timer_Respawn, GetClientUserId(client));
    }
    
    return Plugin_Continue;
}

public Action Timer_Respawn(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);
    
    if(client && IsClientInGame(client) && !IsPlayerAlive(client))
    {
        CS_RespawnPlayer(client);
    }
    
    return Plugin_Stop;
}

public Action Event_WeaponFire(Event event, const char[] name, bool dontBroadcast)
{
    int client = GetClientOfUserId(event.GetInt("userid"));
    
    if(g_bInfiniteAmmo[client] && IsValidClient(client))
    {
        int weapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
        if(weapon != -1)
        {
            SetEntProp(weapon, Prop_Send, "m_iClip1", 999);
            SetEntProp(weapon, Prop_Send, "m_iPrimaryReserveAmmoCount", 999);
        }
    }
    
    return Plugin_Continue;
}

// ============================================================================
// ГЛАВНОЕ МЕНЮ
// ============================================================================

public Action Command_MainMenu(int client, int args)
{
    if(!IsValidClient(client))
        return Plugin_Handled;
    
    ShowMainMenu(client);
    return Plugin_Handled;
}

void ShowMainMenu(int client)
{
    Menu menu = new Menu(MainMenu_Handler);
    menu.SetTitle("=== ГЛАВНОЕ МЕНЮ ===");
    
    menu.AddItem("weapons", "[GUN] Оружие");
    menu.AddItem("teleport", "[TP] Телепорт");
    menu.AddItem("models", "[MDL] Модели");
    menu.AddItem("effects", "[FX] Эффекты");
    menu.AddItem("health", "[HP] Здоровье и Броня");
    menu.AddItem("features", "[+] Дополнительно");
    menu.AddItem("fun", "[FUN] Развлечения");
    menu.AddItem("shop", "[SHOP] Магазин");
    
    if(CheckCommandAccess(client, "sm_admin", ADMFLAG_GENERIC))
        menu.AddItem("admin", "[ADM] Админ Меню");
    
    menu.ExitButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MainMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "weapons"))
            ShowWeaponsMenu(client);
        else if(StrEqual(info, "teleport"))
            ShowTeleportMenu(client);
        else if(StrEqual(info, "models"))
            ShowModelsMenu(client);
        else if(StrEqual(info, "effects"))
            ShowEffectsMenu(client);
        else if(StrEqual(info, "health"))
            ShowHealthMenu(client);
        else if(StrEqual(info, "features"))
            ShowFeaturesMenu(client);
        else if(StrEqual(info, "fun"))
            ShowFunMenu(client);
        else if(StrEqual(info, "shop"))
            ShowShopMenu(client);
        else if(StrEqual(info, "admin"))
            ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

// ============================================================================
// РАСШИРЕННЫЙ МАГАЗИН
// ============================================================================

public Action Command_ShopMenu(int client, int args)
{
    if(!IsValidClient(client))
        return Plugin_Handled;
    
    ShowShopMenu(client);
    return Plugin_Handled;
}

void ShowShopMenu(int client)
{
    int money = GetEntProp(client, Prop_Send, "m_iAccount");
    
    Menu menu = new Menu(ShopMenu_Handler);
    
    char title[256];
    Format(title, sizeof(title), "=== МАГАЗИН ===\nВаш баланс: $%d\n \nДроны: %d шт", money, g_iDroneCount[client]);
    menu.SetTitle(title);
    
    char item[128];
    
    // FPV Дрон
    Format(item, sizeof(item), "[DRONE] FPV Дрон - $%d", DRONE_PRICE);
    menu.AddItem("drone", item);
    
    if(g_iDroneCount[client] > 0)
        menu.AddItem("use_drone", "[USE] Использовать дрон");
    
    // Временные эффекты
    Format(item, sizeof(item), "[GOD] Бессмертие (%.0f сек) - $%d", GOD_DURATION, GOD_PRICE);
    menu.AddItem("god", item);
    
    Format(item, sizeof(item), "[SPD] Скорость x2 (%.0f сек) - $%d", SPEED_DURATION, SPEED_PRICE);
    menu.AddItem("speed", item);
    
    Format(item, sizeof(item), "[INV] Невидимость (%.0f сек) - $%d", INVIS_DURATION, INVIS_PRICE);
    menu.AddItem("invis", item);
    
    Format(item, sizeof(item), "[GRV] Луна (%.0f сек) - $%d", GRAVITY_DURATION, GRAVITY_PRICE);
    menu.AddItem("gravity", item);
    
    // Оружие
    Format(item, sizeof(item), "[AWP] AWP - $%d", AWP_PRICE);
    menu.AddItem("awp", item);
    
    // Утилиты
    Format(item, sizeof(item), "[TP] Телепорт к игроку - $%d", TELEPORT_PRICE);
    menu.AddItem("teleport", item);
    
    Format(item, sizeof(item), "[LIFE] Воскрешение - $%d", RESPAWN_PRICE);
    menu.AddItem("respawn", item);
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int ShopMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        int money = GetEntProp(client, Prop_Send, "m_iAccount");
        
        if(StrEqual(info, "drone"))
        {
            if(money >= DRONE_PRICE)
            {
                SetEntProp(client, Prop_Send, "m_iAccount", money - DRONE_PRICE);
                g_iDroneCount[client]++;
                PrintToChat(client, " \x04[Магазин]\x01 Куплен \x03FPV Дрон\x01! Всего: \x03%d", g_iDroneCount[client]);
                EmitSoundToClient(client, "buttons/button9.wav");
            }
            else
            {
                PrintToChat(client, " \x04[Магазин]\x02 Недостаточно денег! ($%d)", DRONE_PRICE);
            }
            ShowShopMenu(client);
        }
        else if(StrEqual(info, "use_drone"))
        {
            ShowDroneTargetMenu(client);
        }
        else if(StrEqual(info, "god"))
        {
            if(money >= GOD_PRICE)
            {
                SetEntProp(client, Prop_Send, "m_iAccount", money - GOD_PRICE);
                ActivateTempGod(client);
                PrintToChat(client, " \x04[Магазин]\x01 Куплено \x03Бессмертие\x01 на %.0f сек!", GOD_DURATION);
            }
            else
            {
                PrintToChat(client, " \x04[Магазин]\x02 Недостаточно денег! ($%d)", GOD_PRICE);
            }
            ShowShopMenu(client);
        }
        else if(StrEqual(info, "speed"))
        {
            if(money >= SPEED_PRICE)
            {
                SetEntProp(client, Prop_Send, "m_iAccount", money - SPEED_PRICE);
                ActivateTempSpeed(client);
                PrintToChat(client, " \x04[Магазин]\x01 Куплена \x03Скорость x2\x01 на %.0f сек!", SPEED_DURATION);
            }
            else
            {
                PrintToChat(client, " \x04[Магазин]\x02 Недостаточно денег! ($%d)", SPEED_PRICE);
            }
            ShowShopMenu(client);
        }
        else if(StrEqual(info, "invis"))
        {
            if(money >= INVIS_PRICE)
            {
                SetEntProp(client, Prop_Send, "m_iAccount", money - INVIS_PRICE);
                ActivateTempInvis(client);
                PrintToChat(client, " \x04[Магазин]\x01 Куплена \x03Невидимость\x01 на %.0f сек!", INVIS_DURATION);
            }
            else
            {
                PrintToChat(client, " \x04[Магазин]\x02 Недостаточно денег! ($%d)", INVIS_PRICE);
            }
            ShowShopMenu(client);
        }
        else if(StrEqual(info, "gravity"))
        {
            if(money >= GRAVITY_PRICE)
            {
                SetEntProp(client, Prop_Send, "m_iAccount", money - GRAVITY_PRICE);
                ActivateTempGravity(client);
                PrintToChat(client, " \x04[Магазин]\x01 Куплена \x03Гравитация Луны\x01 на %.0f сек!", GRAVITY_DURATION);
            }
            else
            {
                PrintToChat(client, " \x04[Магазин]\x02 Недостаточно денег! ($%d)", GRAVITY_PRICE);
            }
            ShowShopMenu(client);
        }
        else if(StrEqual(info, "awp"))
        {
            if(money >= AWP_PRICE)
            {
                SetEntProp(client, Prop_Send, "m_iAccount", money - AWP_PRICE);
                RemoveWeaponSlot(client, 0);
                GivePlayerItem(client, "weapon_awp");
                PrintToChat(client, " \x04[Магазин]\x01 Куплен \x03AWP\x01!");
            }
            else
            {
                PrintToChat(client, " \x04[Магазин]\x02 Недостаточно денег! ($%d)", AWP_PRICE);
            }
            ShowShopMenu(client);
        }
        else if(StrEqual(info, "teleport"))
        {
            if(money >= TELEPORT_PRICE)
            {
                SetEntProp(client, Prop_Send, "m_iAccount", money - TELEPORT_PRICE);
                ShowShopTeleportMenu(client);
            }
            else
            {
                PrintToChat(client, " \x04[Магазин]\x02 Недостаточно денег! ($%d)", TELEPORT_PRICE);
                ShowShopMenu(client);
            }
        }
        else if(StrEqual(info, "respawn"))
        {
            if(!IsPlayerAlive(client))
            {
                if(money >= RESPAWN_PRICE)
                {
                    SetEntProp(client, Prop_Send, "m_iAccount", money - RESPAWN_PRICE);
                    CS_RespawnPlayer(client);
                    PrintToChat(client, " \x04[Магазин]\x01 Вы \x03воскрешены\x01!");
                }
                else
                {
                    PrintToChat(client, " \x04[Магазин]\x02 Недостаточно денег! ($%d)", RESPAWN_PRICE);
                }
            }
            else
            {
                PrintToChat(client, " \x04[Магазин]\x02 Вы уже живы!");
            }
            ShowShopMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

// ============================================================================
// ФУНКЦИИ ВРЕМЕННЫХ ЭФФЕКТОВ
// ============================================================================

void ActivateTempGod(int client)
{
    if(g_hTempGodTimer[client] != null)
    {
        KillTimer(g_hTempGodTimer[client]);
    }
    
    g_bTempGod[client] = true;
    SetEntProp(client, Prop_Data, "m_takedamage", 0);
    SetEntityRenderColor(client, 255, 215, 0, 255);
    
    g_hTempGodTimer[client] = CreateTimer(GOD_DURATION, Timer_RemoveTempGod, GetClientUserId(client));
}

public Action Timer_RemoveTempGod(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);
    if(client && IsClientInGame(client))
    {
        g_bTempGod[client] = false;
        g_hTempGodTimer[client] = null;
        if(!g_bGodMode[client])
            SetEntProp(client, Prop_Data, "m_takedamage", 2);
        SetEntityRenderColor(client, 255, 255, 255, 255);
        PrintToChat(client, " \x04[Магазин]\x02 Бессмертие закончилось!");
    }
    return Plugin_Stop;
}

void ActivateTempSpeed(int client)
{
    if(g_hTempSpeedTimer[client] != null)
    {
        KillTimer(g_hTempSpeedTimer[client]);
    }
    
    g_bTempSpeed[client] = true;
    SetEntPropFloat(client, Prop_Data, "m_flLaggedMovementValue", 2.0);
    
    g_hTempSpeedTimer[client] = CreateTimer(SPEED_DURATION, Timer_RemoveTempSpeed, GetClientUserId(client));
}

public Action Timer_RemoveTempSpeed(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);
    if(client && IsClientInGame(client))
    {
        g_bTempSpeed[client] = false;
        g_hTempSpeedTimer[client] = null;
        SetEntPropFloat(client, Prop_Data, "m_flLaggedMovementValue", 1.0);
        PrintToChat(client, " \x04[Магазин]\x02 Ускорение закончилось!");
    }
    return Plugin_Stop;
}

void ActivateTempInvis(int client)
{
    if(g_hTempInvisTimer[client] != null)
    {
        KillTimer(g_hTempInvisTimer[client]);
    }
    
    g_bTempInvis[client] = true;
    SetEntityRenderMode(client, RENDER_TRANSCOLOR);
    SetEntityRenderColor(client, 255, 255, 255, 50);
    
    g_hTempInvisTimer[client] = CreateTimer(INVIS_DURATION, Timer_RemoveTempInvis, GetClientUserId(client));
}

public Action Timer_RemoveTempInvis(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);
    if(client && IsClientInGame(client))
    {
        g_bTempInvis[client] = false;
        g_hTempInvisTimer[client] = null;
        SetEntityRenderMode(client, RENDER_NORMAL);
        SetEntityRenderColor(client, 255, 255, 255, 255);
        PrintToChat(client, " \x04[Магазин]\x02 Невидимость закончилась!");
    }
    return Plugin_Stop;
}

void ActivateTempGravity(int client)
{
    if(g_hTempGravityTimer[client] != null)
    {
        KillTimer(g_hTempGravityTimer[client]);
    }
    
    g_bTempGravity[client] = true;
    SetEntityGravity(client, 0.3);
    
    g_hTempGravityTimer[client] = CreateTimer(GRAVITY_DURATION, Timer_RemoveTempGravity, GetClientUserId(client));
}

public Action Timer_RemoveTempGravity(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);
    if(client && IsClientInGame(client))
    {
        g_bTempGravity[client] = false;
        g_hTempGravityTimer[client] = null;
        SetEntityGravity(client, 1.0);
        PrintToChat(client, " \x04[Магазин]\x02 Гравитация восстановлена!");
    }
    return Plugin_Stop;
}

void ShowShopTeleportMenu(int client)
{
    Menu menu = new Menu(ShopTeleportMenu_Handler);
    menu.SetTitle("=== ТЕЛЕПОРТ К ИГРОКУ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && i != client && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[Магазин]\x02 Нет живых игроков!");
        ShowShopMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int ShopTeleportMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            float pos[3];
            GetClientAbsOrigin(target, pos);
            TeleportEntity(client, pos, NULL_VECTOR, NULL_VECTOR);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            PrintToChat(client, " \x04[Магазин]\x01 Телепорт к \x03%s\x01!", targetName);
        }
        else
        {
            PrintToChat(client, " \x04[Магазин]\x02 Игрок недоступен!");
        }
        
        ShowShopMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowShopMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}
void ShowDroneTargetMenu(int client)
{
    Menu menu = new Menu(DroneTargetMenu_Handler);
    menu.SetTitle("=== ВЫБЕРИТЕ ЦЕЛЬ ДЛЯ ДРОНА ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && i != client && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[Дрон]\x02 Нет доступных целей!");
        ShowShopMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int DroneTargetMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            LaunchDrone(client, target);
        }
        else
        {
            PrintToChat(client, " \x04[Дрон]\x02 Цель недоступна!");
            ShowDroneTargetMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowShopMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void LaunchDrone(int client, int target)
{
    if(g_iDroneCount[client] <= 0)
    {
        PrintToChat(client, " \x04[Дрон]\x02 У вас нет дронов!");
        return;
    }
    
    g_iDroneCount[client]--;
    
    // Создаем дрон (используем HE гранату как визуальную модель)
    int drone = CreateEntityByName("hegrenade_projectile");
    
    if(drone == -1)
    {
        PrintToChat(client, " \x04[Дрон]\x02 Ошибка создания дрона!");
        g_iDroneCount[client]++;
        return;
    }
    
    float pos[3], ang[3];
    GetClientEyePosition(client, pos);
    GetClientEyeAngles(client, ang);
    
    // Поднимаем дрон немного выше
    pos[2] += 50.0;
    
    DispatchSpawn(drone);
    TeleportEntity(drone, pos, ang, NULL_VECTOR);
    
    // Делаем дрон видимым
    SetEntityRenderMode(drone, RENDER_TRANSCOLOR);
    SetEntityRenderColor(drone, 255, 0, 0, 255);
    
    g_iDroneEntity[client] = drone;
    g_iDroneTarget[client] = target;
    
    char targetName[MAX_NAME_LENGTH];
    GetClientName(target, targetName, sizeof(targetName));
    
    PrintToChat(client, " \x04[Дрон]\x01 Дрон запущен на цель: \x03%s", targetName);
    PrintToChatAll(" \x04[Дрон]\x02 %N \x01запустил FPV дрон на \x03%N\x01!", client, target);
    
    EmitSoundToAll("weapons/hegrenade/he_bounce-1.wav", drone);
}

public Action Timer_DroneUpdate(Handle timer)
{
    for(int client = 1; client <= MaxClients; client++)
    {
        if(!IsClientInGame(client))
            continue;
            
        int drone = g_iDroneEntity[client];
        int target = g_iDroneTarget[client];
        
        if(drone == -1 || !IsValidEntity(drone))
        {
            g_iDroneEntity[client] = -1;
            g_iDroneTarget[client] = -1;
            continue;
        }
        
        if(target == -1 || !IsClientInGame(target) || !IsPlayerAlive(target))
        {
            // Цель потеряна, взрываем дрон
            ExplodeDrone(client, drone, false);
            continue;
        }
        
        float dronePos[3], targetPos[3];
        GetEntPropVector(drone, Prop_Data, "m_vecOrigin", dronePos);
        GetClientAbsOrigin(target, targetPos);
        targetPos[2] += 40.0; // Целимся в центр тела
        
        float distance = GetVectorDistance(dronePos, targetPos);
        
        // Если дрон близко к цели - взрываем
        if(distance < 50.0)
        {
            ExplodeDrone(client, drone, true);
            continue;
        }
        
        // Направляем дрон к цели
        float direction[3], velocity[3];
        SubtractVectors(targetPos, dronePos, direction);
        NormalizeVector(direction, direction);
        ScaleVector(direction, DRONE_SPEED);
        
        TeleportEntity(drone, NULL_VECTOR, NULL_VECTOR, direction);
        
        // Эффект следа
        int color[4] = {255, 0, 0, 255};
        float endPos[3];
        AddVectors(dronePos, direction, endPos);
        
        TE_SetupBeamPoints(dronePos, endPos, g_iBeamSprite, g_iHaloSprite, 0, 0, 0.1, 2.0, 2.0, 0, 0.0, color, 0);
        TE_SendToAll();
    }
    
    return Plugin_Continue;
}

void ExplodeDrone(int owner, int drone, bool hitTarget)
{
    float pos[3];
    GetEntPropVector(drone, Prop_Data, "m_vecOrigin", pos);
    
    // Визуальный эффект взрыва
    int color[4] = {255, 100, 0, 255};
    TE_SetupBeamRingPoint(pos, 10.0, 300.0, g_iBeamSprite, g_iHaloSprite, 0, 10, 0.5, 20.0, 1.0, color, 10, 0);
    TE_SendToAll();
    
    EmitSoundToAll("weapons/hegrenade/explode3.wav", drone);
    
    if(hitTarget && g_iDroneTarget[owner] != -1)
    {
        int target = g_iDroneTarget[owner];
        
        if(IsClientInGame(target) && IsPlayerAlive(target))
        {
            // Наносим урон
            int health = GetClientHealth(target);
            if(health <= DRONE_DAMAGE)
            {
                ForcePlayerSuicide(target);
                PrintToChatAll(" \x04[Дрон]\x02 %N \x01был уничтожен дроном игрока \x03%N", target, owner);
            }
            else
            {
                SetEntityHealth(target, health - DRONE_DAMAGE);
                PrintToChat(target, " \x04[Дрон]\x02 Вы получили %d урона от дрона!", DRONE_DAMAGE);
            }
        }
    }
    
    // Удаляем дрон
    AcceptEntityInput(drone, "Kill");
    g_iDroneEntity[owner] = -1;
    g_iDroneTarget[owner] = -1;
}

// ============================================================================
// МЕНЮ ОРУЖИЯ
// ============================================================================

void ShowWeaponsMenu(int client)
{
    Menu menu = new Menu(WeaponsMenu_Handler);
    menu.SetTitle("=== ВЫБОР ОРУЖИЯ ===");
    
    menu.AddItem("rifles", "[AR] Автоматы");
    menu.AddItem("snipers", "[AWP] Снайперские винтовки");
    menu.AddItem("smg", "[SMG] Пистолеты-пулемёты");
    menu.AddItem("shotguns", "[SG] Дробовики");
    menu.AddItem("pistols", "[P] Пистолеты");
    menu.AddItem("grenades", "[G] Гранаты");
    menu.AddItem("all_grenades", "[ALL] Выдать все гранаты");
    menu.AddItem("knife", "[K] Ножи");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int WeaponsMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "rifles"))
            ShowRiflesMenu(client);
        else if(StrEqual(info, "snipers"))
            ShowSnipersMenu(client);
        else if(StrEqual(info, "smg"))
            ShowSMGMenu(client);
        else if(StrEqual(info, "shotguns"))
            ShowShotgunsMenu(client);
        else if(StrEqual(info, "pistols"))
            ShowPistolsMenu(client);
        else if(StrEqual(info, "grenades"))
            ShowGrenadesMenu(client);
        else if(StrEqual(info, "knife"))
            ShowKnifeMenu(client);
        else if(StrEqual(info, "all_grenades"))
        {
            GivePlayerItem(client, "weapon_hegrenade");
            GivePlayerItem(client, "weapon_flashbang");
            GivePlayerItem(client, "weapon_flashbang");
            GivePlayerItem(client, "weapon_smokegrenade");
            GivePlayerItem(client, "weapon_molotov");
            GivePlayerItem(client, "weapon_decoy");
            PrintToChat(client, " \x04[Меню]\x01 Вы получили все гранаты!");
            ShowWeaponsMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowRiflesMenu(int client)
{
    Menu menu = new Menu(RiflesMenu_Handler);
    menu.SetTitle("=== АВТОМАТЫ ===");
    
    menu.AddItem("weapon_ak47", "AK-47");
    menu.AddItem("weapon_m4a1", "M4A4");
    menu.AddItem("weapon_m4a1_silencer", "M4A1-S");
    menu.AddItem("weapon_aug", "AUG");
    menu.AddItem("weapon_sg556", "SG 553");
    menu.AddItem("weapon_famas", "FAMAS");
    menu.AddItem("weapon_galilar", "Galil AR");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int RiflesMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char weapon[32];
        menu.GetItem(param2, weapon, sizeof(weapon));
        
        RemoveWeaponSlot(client, 0);
        GivePlayerItem(client, weapon);
        PrintToChat(client, " \x04[Меню]\x01 Вы получили \x03%s", weapon);
        ShowRiflesMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowWeaponsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowSnipersMenu(int client)
{
    Menu menu = new Menu(SnipersMenu_Handler);
    menu.SetTitle("=== СНАЙПЕРСКИЕ ВИНТОВКИ ===");
    
    menu.AddItem("weapon_awp", "AWP");
    menu.AddItem("weapon_ssg08", "SSG 08 (Scout)");
    menu.AddItem("weapon_g3sg1", "G3SG1");
    menu.AddItem("weapon_scar20", "SCAR-20");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int SnipersMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char weapon[32];
        menu.GetItem(param2, weapon, sizeof(weapon));
        
        RemoveWeaponSlot(client, 0);
        GivePlayerItem(client, weapon);
        PrintToChat(client, " \x04[Меню]\x01 Вы получили \x03%s", weapon);
        ShowSnipersMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowWeaponsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowSMGMenu(int client)
{
    Menu menu = new Menu(SMGMenu_Handler);
    menu.SetTitle("=== ПИСТОЛЕТЫ-ПУЛЕМЁТЫ ===");
    
    menu.AddItem("weapon_mp9", "MP9");
    menu.AddItem("weapon_mac10", "MAC-10");
    menu.AddItem("weapon_mp7", "MP7");
    menu.AddItem("weapon_ump45", "UMP-45");
    menu.AddItem("weapon_p90", "P90");
    menu.AddItem("weapon_bizon", "PP-Bizon");
    menu.AddItem("weapon_mp5sd", "MP5-SD");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int SMGMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char weapon[32];
        menu.GetItem(param2, weapon, sizeof(weapon));
        
        RemoveWeaponSlot(client, 0);
        GivePlayerItem(client, weapon);
        PrintToChat(client, " \x04[Меню]\x01 Вы получили \x03%s", weapon);
        ShowSMGMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowWeaponsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowShotgunsMenu(int client)
{
    Menu menu = new Menu(ShotgunsMenu_Handler);
    menu.SetTitle("=== ДРОБОВИКИ ===");
    
    menu.AddItem("weapon_nova", "Nova");
    menu.AddItem("weapon_xm1014", "XM1014");
    menu.AddItem("weapon_mag7", "MAG-7");
    menu.AddItem("weapon_sawedoff", "Sawed-Off");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int ShotgunsMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char weapon[32];
        menu.GetItem(param2, weapon, sizeof(weapon));
        
        RemoveWeaponSlot(client, 0);
        GivePlayerItem(client, weapon);
        PrintToChat(client, " \x04[Меню]\x01 Вы получили \x03%s", weapon);
        ShowShotgunsMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowWeaponsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowPistolsMenu(int client)
{
    Menu menu = new Menu(PistolsMenu_Handler);
    menu.SetTitle("=== ПИСТОЛЕТЫ ===");
    
    menu.AddItem("weapon_deagle", "Desert Eagle");
    menu.AddItem("weapon_revolver", "R8 Revolver");
    menu.AddItem("weapon_elite", "Dual Berettas");
    menu.AddItem("weapon_fiveseven", "Five-SeveN");
    menu.AddItem("weapon_tec9", "Tec-9");
    menu.AddItem("weapon_cz75a", "CZ75-Auto");
    menu.AddItem("weapon_p250", "P250");
    menu.AddItem("weapon_glock", "Glock-18");
    menu.AddItem("weapon_usp_silencer", "USP-S");
    menu.AddItem("weapon_hkp2000", "P2000");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int PistolsMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char weapon[32];
        menu.GetItem(param2, weapon, sizeof(weapon));
        
        RemoveWeaponSlot(client, 1);
        GivePlayerItem(client, weapon);
        PrintToChat(client, " \x04[Меню]\x01 Вы получили \x03%s", weapon);
        ShowPistolsMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowWeaponsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowGrenadesMenu(int client)
{
    Menu menu = new Menu(GrenadesMenu_Handler);
    menu.SetTitle("=== ГРАНАТЫ ===");
    
    menu.AddItem("weapon_hegrenade", "[HE] Осколочная граната");
    menu.AddItem("weapon_flashbang", "[FB] Световая граната");
    menu.AddItem("weapon_smokegrenade", "[SM] Дымовая граната");
    menu.AddItem("weapon_molotov", "[ML] Коктейль Молотова");
    menu.AddItem("weapon_incgrenade", "[IN] Зажигательная граната");
    menu.AddItem("weapon_decoy", "[DC] Ловушка");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int GrenadesMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char weapon[32];
        menu.GetItem(param2, weapon, sizeof(weapon));
        
        GivePlayerItem(client, weapon);
        PrintToChat(client, " \x04[Меню]\x01 Вы получили \x03%s", weapon);
        ShowGrenadesMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowWeaponsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowKnifeMenu(int client)
{
    Menu menu = new Menu(KnifeMenu_Handler);
    menu.SetTitle("=== НОЖИ ===");
    
    menu.AddItem("weapon_knife", "[K] Стандартный нож");
    menu.AddItem("weapon_knife_t", "[T] Нож террористов");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int KnifeMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char weapon[32];
        menu.GetItem(param2, weapon, sizeof(weapon));
        
        RemoveWeaponSlot(client, 2);
        GivePlayerItem(client, weapon);
        PrintToChat(client, " \x04[Меню]\x01 Вы получили \x03%s", weapon);
        ShowKnifeMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowWeaponsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

// ============================================================================
// МЕНЮ ТЕЛЕПОРТА
// ============================================================================

void ShowTeleportMenu(int client)
{
    Menu menu = new Menu(TeleportMenu_Handler);
    menu.SetTitle("=== ТЕЛЕПОРТ ===");
    
    menu.AddItem("spawn_t", "[T] Спавн T");
    menu.AddItem("spawn_ct", "[CT] Спавн CT");
    menu.AddItem("player", "[P] К игроку");
    menu.AddItem("bring", "[B] Телепортировать игрока к себе");
    menu.AddItem("save", "[S] Сохранить позицию");
    menu.AddItem("load", "[L] Загрузить позицию");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int TeleportMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "spawn_t"))
        {
            TeleportToSpawn(client, CS_TEAM_T);
            PrintToChat(client, " \x04[Меню]\x01 Вы телепортированы на спавн T!");
            ShowTeleportMenu(client);
        }
        else if(StrEqual(info, "spawn_ct"))
        {
            TeleportToSpawn(client, CS_TEAM_CT);
            PrintToChat(client, " \x04[Меню]\x01 Вы телепортированы на спавн CT!");
            ShowTeleportMenu(client);
        }
        else if(StrEqual(info, "player"))
        {
            ShowPlayerTeleportMenu(client);
        }
        else if(StrEqual(info, "bring"))
        {
            ShowBringPlayerMenu(client);
        }
        else if(StrEqual(info, "save"))
        {
            GetClientAbsOrigin(client, g_fSavedPos[client]);
            GetClientEyeAngles(client, g_fSavedAng[client]);
            g_bHasSavedPos[client] = true;
            PrintToChat(client, " \x04[Меню]\x01 Позиция сохранена!");
            ShowTeleportMenu(client);
        }
        else if(StrEqual(info, "load"))
        {
            if(g_bHasSavedPos[client])
            {
                TeleportEntity(client, g_fSavedPos[client], g_fSavedAng[client], NULL_VECTOR);
                PrintToChat(client, " \x04[Меню]\x01 Вы телепортированы на сохраненную позицию!");
            }
            else
            {
                PrintToChat(client, " \x04[Меню]\x02 У вас нет сохраненной позиции!");
            }
            ShowTeleportMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void TeleportToSpawn(int client, int team)
{
    int spawn = -1;
    char className[32];
    
    if(team == CS_TEAM_T)
        className = "info_player_terrorist";
    else
        className = "info_player_counterterrorist";
    
    spawn = FindEntityByClassname(-1, className);
    
    if(spawn != -1)
    {
        float pos[3], ang[3];
        GetEntPropVector(spawn, Prop_Data, "m_vecOrigin", pos);
        GetEntPropVector(spawn, Prop_Data, "m_angRotation", ang);
        TeleportEntity(client, pos, ang, NULL_VECTOR);
    }
}

void ShowPlayerTeleportMenu(int client)
{
    Menu menu = new Menu(PlayerTeleportMenu_Handler);
    menu.SetTitle("=== ТЕЛЕПОРТ К ИГРОКУ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && i != client && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[Меню]\x02 Нет доступных игроков для телепорта!");
        ShowTeleportMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int PlayerTeleportMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            float pos[3];
            GetClientAbsOrigin(target, pos);
            TeleportEntity(client, pos, NULL_VECTOR, NULL_VECTOR);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            PrintToChat(client, " \x04[Меню]\x01 Вы телепортированы к игроку \x03%s", targetName);
        }
        else
        {
            PrintToChat(client, " \x04[Меню]\x02 Игрок недоступен!");
        }
        
        ShowPlayerTeleportMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowTeleportMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowBringPlayerMenu(int client)
{
    Menu menu = new Menu(BringPlayerMenu_Handler);
    menu.SetTitle("=== ТЕЛЕПОРТИРОВАТЬ ИГРОКА К СЕБЕ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && i != client && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[Меню]\x02 Нет доступных игроков!");
        ShowTeleportMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int BringPlayerMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            float pos[3];
            GetClientAbsOrigin(client, pos);
            TeleportEntity(target, pos, NULL_VECTOR, NULL_VECTOR);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            PrintToChat(client, " \x04[Меню]\x01 Игрок \x03%s\x01 телепортирован к вам!", targetName);
            PrintToChat(target, " \x04[Меню]\x01 Вы были телепортированы!");
        }
        else
        {
            PrintToChat(client, " \x04[Меню]\x02 Игрок недоступен!");
        }
        
        ShowBringPlayerMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowTeleportMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

// ============================================================================
// ���� �������
// ============================================================================

void ShowModelsMenu(int client)
{
    Menu menu = new Menu(ModelsMenu_Handler);
    menu.SetTitle("=== ������ ===");
    
    menu.AddItem("default", "[OK] ����������� ������");
    menu.AddItem("invisible", "[INV] �����������");
    menu.AddItem("glow", "[GLW] ��������");
    menu.AddItem("color", "[CLR] ���� ������");
    menu.AddItem("transparency", "[TRN] ������������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int ModelsMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "default"))
        {
            SetEntityRenderMode(client, RENDER_NORMAL);
            SetEntityRenderColor(client, 255, 255, 255, 255);
            PrintToChat(client, " \x04[����]\x01 ����������� ������ �������������!");
            ShowModelsMenu(client);
        }
        else if(StrEqual(info, "invisible"))
        {
            SetEntityRenderMode(client, RENDER_TRANSCOLOR);
            SetEntityRenderColor(client, 255, 255, 255, 0);
            PrintToChat(client, " \x04[����]\x01 �� ����� ���������!");
            ShowModelsMenu(client);
        }
        else if(StrEqual(info, "glow"))
        {
            SetEntityRenderMode(client, RENDER_GLOW);
            SetEntityRenderColor(client, 0, 255, 0, 255);
            PrintToChat(client, " \x04[����]\x01 �������� ������������!");
            ShowModelsMenu(client);
        }
        else if(StrEqual(info, "color"))
        {
            ShowColorMenu(client);
        }
        else if(StrEqual(info, "transparency"))
        {
            ShowTransparencyMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowColorMenu(int client)
{
    Menu menu = new Menu(ColorMenu_Handler);
    menu.SetTitle("=== ����� ����� ===");
    
    menu.AddItem("red", "[R] �������");
    menu.AddItem("green", "[G] �������");
    menu.AddItem("blue", "[B] �����");
    menu.AddItem("yellow", "[Y] ������");
    menu.AddItem("pink", "[P] �������");
    menu.AddItem("orange", "[O] ���������");
    menu.AddItem("purple", "[V] ����������");
    menu.AddItem("cyan", "[C] �������");
    menu.AddItem("white", "[W] �����");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int ColorMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        SetEntityRenderMode(client, RENDER_TRANSCOLOR);
        
        if(StrEqual(info, "red"))
            SetEntityRenderColor(client, 255, 0, 0, 255);
        else if(StrEqual(info, "green"))
            SetEntityRenderColor(client, 0, 255, 0, 255);
        else if(StrEqual(info, "blue"))
            SetEntityRenderColor(client, 0, 0, 255, 255);
        else if(StrEqual(info, "yellow"))
            SetEntityRenderColor(client, 255, 255, 0, 255);
        else if(StrEqual(info, "pink"))
            SetEntityRenderColor(client, 255, 0, 255, 255);
        else if(StrEqual(info, "orange"))
            SetEntityRenderColor(client, 255, 165, 0, 255);
        else if(StrEqual(info, "purple"))
            SetEntityRenderColor(client, 128, 0, 128, 255);
        else if(StrEqual(info, "cyan"))
            SetEntityRenderColor(client, 0, 255, 255, 255);
        else if(StrEqual(info, "white"))
            SetEntityRenderColor(client, 255, 255, 255, 255);
        
        PrintToChat(client, " \x04[����]\x01 ���� ������ �������!");
        ShowColorMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowModelsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowTransparencyMenu(int client)
{
    Menu menu = new Menu(TransparencyMenu_Handler);
    menu.SetTitle("=== ������������ ===");
    
    menu.AddItem("255", "100% (������������)");
    menu.AddItem("200", "78%");
    menu.AddItem("150", "59%");
    menu.AddItem("100", "39%");
    menu.AddItem("50", "20%");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int TransparencyMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        int alpha = StringToInt(info);
        SetEntityRenderMode(client, RENDER_TRANSCOLOR);
        SetEntityRenderColor(client, 255, 255, 255, alpha);
        
        PrintToChat(client, " \x04[����]\x01 ������������ ����������� �� \x03%d", alpha);
        ShowTransparencyMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowModelsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

// ============================================================================
// ���� ��������
// ============================================================================

void ShowEffectsMenu(int client)
{
    Menu menu = new Menu(EffectsMenu_Handler);
    menu.SetTitle("=== ������� ===");
    
    char godStatus[32], noclipStatus[32], bhopStatus[32];
    Format(godStatus, sizeof(godStatus), "[GOD] ���������� [%s]", g_bGodMode[client] ? "ON" : "OFF");
    Format(noclipStatus, sizeof(noclipStatus), "[NC] NoClip [%s]", g_bNoClip[client] ? "ON" : "OFF");
    Format(bhopStatus, sizeof(bhopStatus), "[BH] BunnyHop [%s]", g_bBhop[client] ? "ON" : "OFF");
    
    menu.AddItem("godmode", godStatus);
    menu.AddItem("speed", "[SPD] ��������");
    menu.AddItem("gravity", "[GRV] ����������");
    menu.AddItem("noclip", noclipStatus);
    menu.AddItem("bhop", bhopStatus);
    menu.AddItem("fov", "[FOV] ���� ������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int EffectsMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "godmode"))
        {
            g_bGodMode[client] = !g_bGodMode[client];
            SetEntProp(client, Prop_Data, "m_takedamage", g_bGodMode[client] ? 0 : 2);
            PrintToChat(client, " \x04[����]\x01 ����������: %s", g_bGodMode[client] ? "\x04���" : "\x02����");
            ShowEffectsMenu(client);
        }
        else if(StrEqual(info, "speed"))
        {
            ShowSpeedMenu(client);
        }
        else if(StrEqual(info, "gravity"))
        {
            ShowGravityMenu(client);
        }
        else if(StrEqual(info, "noclip"))
        {
            g_bNoClip[client] = !g_bNoClip[client];
            SetEntityMoveType(client, g_bNoClip[client] ? MOVETYPE_NOCLIP : MOVETYPE_WALK);
            PrintToChat(client, " \x04[����]\x01 NoClip: %s", g_bNoClip[client] ? "\x04���" : "\x02����");
            ShowEffectsMenu(client);
        }
        else if(StrEqual(info, "bhop"))
        {
            g_bBhop[client] = !g_bBhop[client];
            PrintToChat(client, " \x04[����]\x01 BunnyHop: %s", g_bBhop[client] ? "\x04���" : "\x02����");
            ShowEffectsMenu(client);
        }
        else if(StrEqual(info, "fov"))
        {
            ShowFOVMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowSpeedMenu(int client)
{
    Menu menu = new Menu(SpeedMenu_Handler);
    menu.SetTitle("=== �������� ===");
    
    menu.AddItem("0.5", "[0.5x] ��������");
    menu.AddItem("1.0", "[1.0x] �����");
    menu.AddItem("1.5", "[1.5x] ������");
    menu.AddItem("2.0", "[2.0x] ����� ������");
    menu.AddItem("3.0", "[3.0x] ����� ������");
    menu.AddItem("5.0", "[5.0x] ������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int SpeedMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        float speed = StringToFloat(info);
        SetEntPropFloat(client, Prop_Data, "m_flLaggedMovementValue", speed);
        PrintToChat(client, " \x04[����]\x01 �������� ����������� �� \x03x%.1f", speed);
        ShowSpeedMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowEffectsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowGravityMenu(int client)
{
    Menu menu = new Menu(GravityMenu_Handler);
    menu.SetTitle("=== ���������� ===");
    
    menu.AddItem("0.1", "[0.1x] ����");
    menu.AddItem("0.3", "[0.3x] ����");
    menu.AddItem("0.5", "[0.5x] ������");
    menu.AddItem("1.0", "[1.0x] �����");
    menu.AddItem("2.0", "[2.0x] �������");
    menu.AddItem("5.0", "[5.0x] ����� �������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int GravityMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        float gravity = StringToFloat(info);
        SetEntityGravity(client, gravity);
        PrintToChat(client, " \x04[����]\x01 ���������� ����������� �� \x03x%.1f", gravity);
        ShowGravityMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowEffectsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowFOVMenu(int client)
{
    Menu menu = new Menu(FOVMenu_Handler);
    menu.SetTitle("=== ���� ������ (FOV) ===");
    
    menu.AddItem("60", "60 (�����)");
    menu.AddItem("90", "90 (��������)");
    menu.AddItem("100", "100");
    menu.AddItem("110", "110");
    menu.AddItem("120", "120 (�������)");
    menu.AddItem("130", "130 (����� �������)");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int FOVMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        int fov = StringToInt(info);
        SetEntProp(client, Prop_Send, "m_iFOV", fov);
        SetEntProp(client, Prop_Send, "m_iDefaultFOV", fov);
        PrintToChat(client, " \x04[����]\x01 FOV ���������� �� \x03%d", fov);
        ShowFOVMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowEffectsMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

public Action OnPlayerRunCmd(int client, int &buttons)
{
    if(g_bBhop[client] && (buttons & IN_JUMP) && !(GetEntityFlags(client) & FL_ONGROUND))
    {
        buttons &= ~IN_JUMP;
    }
    
    return Plugin_Continue;
}

// ============================================================================
// ���� ��������
// ============================================================================

void ShowHealthMenu(int client)
{
    Menu menu = new Menu(HealthMenu_Handler);
    menu.SetTitle("=== �������� � ����� ===");
    
    menu.AddItem("hp_50", "[+50] +50 HP");
    menu.AddItem("hp_100", "[100] 100 HP");
    menu.AddItem("hp_200", "[200] 200 HP");
    menu.AddItem("hp_500", "[500] 500 HP");
    menu.AddItem("hp_1000", "[1K] 1000 HP");
    menu.AddItem("hp_max", "[MAX] 9999 HP");
    menu.AddItem("armor_100", "[ARM] 100 �����");
    menu.AddItem("full", "[FULL] ������ ��������������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int HealthMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "hp_50"))
        {
            int hp = GetClientHealth(client);
            SetEntityHealth(client, hp + 50);
            PrintToChat(client, " \x04[����]\x01 +50 HP!");
        }
        else if(StrEqual(info, "hp_100"))
        {
            SetEntityHealth(client, 100);
            PrintToChat(client, " \x04[����]\x01 �������� ����������� �� 100!");
        }
        else if(StrEqual(info, "hp_200"))
        {
            SetEntityHealth(client, 200);
            PrintToChat(client, " \x04[����]\x01 �������� ����������� �� 200!");
        }
        else if(StrEqual(info, "hp_500"))
        {
            SetEntityHealth(client, 500);
            PrintToChat(client, " \x04[����]\x01 �������� ����������� �� 500!");
        }
        else if(StrEqual(info, "hp_1000"))
        {
            SetEntityHealth(client, 1000);
            PrintToChat(client, " \x04[����]\x01 �������� ����������� �� 1000!");
        }
        else if(StrEqual(info, "hp_max"))
        {
            SetEntityHealth(client, 9999);
            PrintToChat(client, " \x04[����]\x01 �������� ����������� �� 9999!");
        }
        else if(StrEqual(info, "armor_100"))
        {
            SetEntProp(client, Prop_Send, "m_ArmorValue", 100);
            SetEntProp(client, Prop_Send, "m_bHasHelmet", 1);
            PrintToChat(client, " \x04[����]\x01 ����� ����������� �� 100!");
        }
        else if(StrEqual(info, "full"))
        {
            SetEntityHealth(client, 100);
            SetEntProp(client, Prop_Send, "m_ArmorValue", 100);
            SetEntProp(client, Prop_Send, "m_bHasHelmet", 1);
            PrintToChat(client, " \x04[����]\x01 ������ ��������������!");
        }
        
        ShowHealthMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

// ============================================================================
// ���� �������������� �������
// ============================================================================

void ShowFeaturesMenu(int client)
{
    Menu menu = new Menu(FeaturesMenu_Handler);
    menu.SetTitle("=== �������������� ������� ===");
    
    char ammoStatus[64], respawnStatus[64], thirdPersonStatus[64];
    Format(ammoStatus, sizeof(ammoStatus), "[INF] ����������� ������� [%s]", g_bInfiniteAmmo[client] ? "ON" : "OFF");
    Format(respawnStatus, sizeof(respawnStatus), "[AR] ����-������� [%s]", g_bAutoRespawn[client] ? "ON" : "OFF");
    Format(thirdPersonStatus, sizeof(thirdPersonStatus), "[3P] ��� �� 3-�� ���� [%s]", g_bThirdPerson[client] ? "ON" : "OFF");
    
    menu.AddItem("infinite_ammo", ammoStatus);
    menu.AddItem("auto_respawn", respawnStatus);
    menu.AddItem("third_person", thirdPersonStatus);
    menu.AddItem("money", "[$] ������");
    menu.AddItem("suicide", "[X] ������");
    menu.AddItem("respawn_now", "[R] ����������� ������");
    menu.AddItem("strip_weapons", "[DEL] ������ ��� ������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int FeaturesMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "infinite_ammo"))
        {
            g_bInfiniteAmmo[client] = !g_bInfiniteAmmo[client];
            PrintToChat(client, " \x04[����]\x01 ����������� �������: %s", g_bInfiniteAmmo[client] ? "\x04���" : "\x02����");
            ShowFeaturesMenu(client);
        }
        else if(StrEqual(info, "auto_respawn"))
        {
            g_bAutoRespawn[client] = !g_bAutoRespawn[client];
            PrintToChat(client, " \x04[����]\x01 ����-�������: %s", g_bAutoRespawn[client] ? "\x04���" : "\x02����");
            ShowFeaturesMenu(client);
        }
        else if(StrEqual(info, "third_person"))
        {
            g_bThirdPerson[client] = !g_bThirdPerson[client];
            SetEntPropEnt(client, Prop_Send, "m_hObserverTarget", g_bThirdPerson[client] ? 0 : -1);
            SetEntProp(client, Prop_Send, "m_iObserverMode", g_bThirdPerson[client] ? 1 : 0);
            SetEntProp(client, Prop_Send, "m_bDrawViewmodel", g_bThirdPerson[client] ? 0 : 1);
            SetEntProp(client, Prop_Send, "m_iFOV", g_bThirdPerson[client] ? 120 : 90);
            PrintToChat(client, " \x04[����]\x01 ��� �� 3-�� ����: %s", g_bThirdPerson[client] ? "\x04���" : "\x02����");
            ShowFeaturesMenu(client);
        }
        else if(StrEqual(info, "money"))
        {
            ShowMoneyMenu(client);
        }
        else if(StrEqual(info, "suicide"))
        {
            if(IsPlayerAlive(client))
            {
                ForcePlayerSuicide(client);
                PrintToChat(client, " \x04[����]\x02 �� ��������� ������!");
            }
            else
            {
                PrintToChat(client, " \x04[����]\x02 �� ��� ������!");
            }
            ShowFeaturesMenu(client);
        }
        else if(StrEqual(info, "respawn_now"))
        {
            if(!IsPlayerAlive(client))
            {
                CS_RespawnPlayer(client);
                PrintToChat(client, " \x04[����]\x01 �� �����������!");
            }
            else
            {
                PrintToChat(client, " \x04[����]\x02 �� ��� ����!");
            }
            ShowFeaturesMenu(client);
        }
        else if(StrEqual(info, "strip_weapons"))
        {
            for(int i = 0; i < 5; i++)
            {
                RemoveWeaponSlot(client, i);
            }
            PrintToChat(client, " \x04[����]\x01 ��� ������ ������!");
            ShowFeaturesMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowMoneyMenu(int client)
{
    Menu menu = new Menu(MoneyMenu_Handler);
    menu.SetTitle("=== ������ ===");
    
    menu.AddItem("1000", "[$] +1,000");
    menu.AddItem("5000", "[$] +5,000");
    menu.AddItem("10000", "[$] +10,000");
    menu.AddItem("16000", "[$] 16,000 (��������)");
    menu.AddItem("0", "[X] �������� ������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int MoneyMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        int amount = StringToInt(info);
        
        if(amount == 0)
        {
            SetEntProp(client, Prop_Send, "m_iAccount", 0);
            PrintToChat(client, " \x04[����]\x01 ���� ������ ��������!");
        }
        else if(amount == 16000)
        {
            SetEntProp(client, Prop_Send, "m_iAccount", 16000);
            PrintToChat(client, " \x04[����]\x01 ����������� \x03$16,000");
        }
        else
        {
            int currentMoney = GetEntProp(client, Prop_Send, "m_iAccount");
            int newMoney = currentMoney + amount;
            if(newMoney > 16000) newMoney = 16000;
            SetEntProp(client, Prop_Send, "m_iAccount", newMoney);
            PrintToChat(client, " \x04[����]\x01 +\x03$%d \x01(�����: \x03$%d\x01)", amount, newMoney);
        }
        
        ShowMoneyMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowFeaturesMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

// ============================================================================
// ���� �����������
// ============================================================================

void ShowFunMenu(int client)
{
    Menu menu = new Menu(FunMenu_Handler);
    menu.SetTitle("=== ����������� ===");
    
    menu.AddItem("beacon", "[BCN] ���� (��� �����)");
    menu.AddItem("drug", "[DRG] ������ ����������");
    menu.AddItem("freeze_bomb", "[FRZ] ������� �����");
    menu.AddItem("fire_bomb", "[FIR] �������� �����");
    menu.AddItem("timebomb", "[TMB] ����� ������ ������������ ��������");
    menu.AddItem("rocket", "[RKT] �������� ������");
    menu.AddItem("nofall", "[NF] ��������� ���� �� �������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int FunMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "beacon"))
        {
            CreateBeacon(client);
            PrintToChat(client, " \x04[����]\x01 ���� �����������!");
            ShowFunMenu(client);
        }
        else if(StrEqual(info, "drug"))
        {
            ApplyDrugEffect(client);
            PrintToChat(client, " \x04[����]\x01 ������ ���������� �����������!");
            ShowFunMenu(client);
        }
        else if(StrEqual(info, "freeze_bomb"))
        {
            CreateFreezeBomb(client);
            PrintToChat(client, " \x04[����]\x01 ������� ����� �������!");
            ShowFunMenu(client);
        }
        else if(StrEqual(info, "fire_bomb"))
        {
            CreateFireBomb(client);
            PrintToChat(client, " \x04[����]\x01 �������� ����� �������!");
            ShowFunMenu(client);
        }
        else if(StrEqual(info, "timebomb"))
        {
            CreateTimeBomb(client);
            PrintToChat(client, " \x04[����]\x01 �� ����� ������! ����� ����� 5 ������!");
            ShowFunMenu(client);
        }
        else if(StrEqual(info, "rocket"))
        {
            RocketJump(client);
            PrintToChat(client, " \x04[����]\x01 �������� ������!");
            ShowFunMenu(client);
        }
        else if(StrEqual(info, "nofall"))
        {
            SetEntPropFloat(client, Prop_Send, "m_flFallVelocity", 0.0);
            PrintToChat(client, " \x04[����]\x01 ���� �� ������� �������� �� 10 ������!");
            CreateTimer(10.0, Timer_ResetFallDamage, GetClientUserId(client));
            ShowFunMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void CreateBeacon(int client)
{
    float pos[3];
    GetClientAbsOrigin(client, pos);
    pos[2] += 10.0;
    
    int color[4] = {0, 255, 0, 255};
    
    TE_SetupBeamRingPoint(pos, 10.0, 400.0, g_iBeamSprite, g_iHaloSprite, 0, 15, 0.5, 5.0, 0.0, color, 10, 0);
    TE_SendToAll();
    
    TE_SetupBeamRingPoint(pos, 10.0, 400.0, g_iBeamSprite, g_iHaloSprite, 0, 10, 0.6, 10.0, 0.5, color, 10, 0);
    TE_SendToAll();
}

void ApplyDrugEffect(int client)
{
    float angles[3];
    GetClientEyeAngles(client, angles);
    
    angles[2] = 60.0;
    TeleportEntity(client, NULL_VECTOR, angles, NULL_VECTOR);
    
    CreateTimer(0.1, Timer_DrugEffect, GetClientUserId(client), TIMER_REPEAT);
}

public Action Timer_DrugEffect(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);
    
    if(!client || !IsClientInGame(client))
        return Plugin_Stop;
    
    static int count = 0;
    count++;
    
    if(count >= 50)
    {
        count = 0;
        float angles[3];
        GetClientEyeAngles(client, angles);
        angles[2] = 0.0;
        TeleportEntity(client, NULL_VECTOR, angles, NULL_VECTOR);
        return Plugin_Stop;
    }
    
    float angles[3];
    GetClientEyeAngles(client, angles);
    angles[2] = GetRandomFloat(-50.0, 50.0);
    TeleportEntity(client, NULL_VECTOR, angles, NULL_VECTOR);
    
    return Plugin_Continue;
}

void CreateFreezeBomb(int client)
{
    float pos[3];
    GetClientAbsOrigin(client, pos);
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && IsPlayerAlive(i) && i != client)
        {
            float targetPos[3];
            GetClientAbsOrigin(i, targetPos);
            
            float distance = GetVectorDistance(pos, targetPos);
            
            if(distance <= 300.0)
            {
                SetEntityMoveType(i, MOVETYPE_NONE);
                SetEntityRenderColor(i, 0, 150, 255, 255);
                
                CreateTimer(3.0, Timer_UnfreezePlayer, GetClientUserId(i));
                PrintToChat(i, " \x04[����]\x01 �� ���������� �� 3 �������!");
            }
        }
    }
    
    int color[4] = {0, 150, 255, 255};
    TE_SetupBeamRingPoint(pos, 10.0, 300.0, g_iBeamSprite, g_iHaloSprite, 0, 10, 0.5, 10.0, 0.0, color, 10, 0);
    TE_SendToAll();
}

public Action Timer_UnfreezePlayer(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);
    
    if(client && IsClientInGame(client) && IsPlayerAlive(client))
    {
        SetEntityMoveType(client, MOVETYPE_WALK);
        SetEntityRenderColor(client, 255, 255, 255, 255);
        PrintToChat(client, " \x04[����]\x01 �� �����������!");
    }
    
    return Plugin_Stop;
}

void CreateFireBomb(int client)
{
    float pos[3];
    GetClientAbsOrigin(client, pos);
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && IsPlayerAlive(i) && i != client)
        {
            float targetPos[3];
            GetClientAbsOrigin(i, targetPos);
            
            float distance = GetVectorDistance(pos, targetPos);
            
            if(distance <= 300.0)
            {
                IgniteEntity(i, 5.0);
                PrintToChat(i, " \x04[����]\x02 �� ������!");
            }
        }
    }
    
    int color[4] = {255, 100, 0, 255};
    TE_SetupBeamRingPoint(pos, 10.0, 300.0, g_iBeamSprite, g_iHaloSprite, 0, 10, 0.5, 10.0, 0.0, color, 10, 0);
    TE_SendToAll();
}

void CreateTimeBomb(int client)
{
    SetEntityRenderColor(client, 255, 0, 0, 255);
    
    DataPack pack;
    CreateDataTimer(1.0, Timer_TimeBomb, pack, TIMER_REPEAT);
    pack.WriteCell(GetClientUserId(client));
    pack.WriteCell(5);
}

public Action Timer_TimeBomb(Handle timer, DataPack pack)
{
    pack.Reset();
    int userid = pack.ReadCell();
    int countdown = pack.ReadCell();
    
    int client = GetClientOfUserId(userid);
    
    if(!client || !IsClientInGame(client) || !IsPlayerAlive(client))
        return Plugin_Stop;
    
    countdown--;
    
    if(countdown <= 0)
    {
        float pos[3];
        GetClientAbsOrigin(client, pos);
        
        for(int i = 1; i <= MaxClients; i++)
        {
            if(IsClientInGame(i) && IsPlayerAlive(i))
            {
                float targetPos[3];
                GetClientAbsOrigin(i, targetPos);
                
                float distance = GetVectorDistance(pos, targetPos);
                
                if(distance <= 400.0)
                {
                    int damage = RoundToNearest(200.0 * (1.0 - (distance / 400.0)));
                    if(damage > 0)
                    {
                        int health = GetClientHealth(i);
                        int newHealth = health - damage;
                        if(newHealth <= 0)
                            ForcePlayerSuicide(i);
                        else
                            SetEntityHealth(i, newHealth);
                    }
                }
            }
        }
        
        int color[4] = {255, 0, 0, 255};
        TE_SetupBeamRingPoint(pos, 10.0, 400.0, g_iBeamSprite, g_iHaloSprite, 0, 10, 1.0, 10.0, 0.0, color, 10, 0);
        TE_SendToAll();
        
        SetEntityRenderColor(client, 255, 255, 255, 255);
        PrintToChatAll(" \x04[����]\x02 �����! ����� ���������!");
        
        return Plugin_Stop;
    }
    
    PrintToChat(client, " \x04[����]\x02 ����� ����� \x03%d\x02 ������!", countdown);
    
    DataPack newPack;
    CreateDataTimer(1.0, Timer_TimeBomb, newPack, TIMER_REPEAT);
    newPack.WriteCell(userid);
    newPack.WriteCell(countdown);
    
    return Plugin_Stop;
}

void RocketJump(int client)
{
    float velocity[3];
    velocity[0] = 0.0;
    velocity[1] = 0.0;
    velocity[2] = 800.0;
    
    TeleportEntity(client, NULL_VECTOR, NULL_VECTOR, velocity);
}

public Action Timer_ResetFallDamage(Handle timer, int userid)
{
    int client = GetClientOfUserId(userid);
    
    if(client && IsClientInGame(client))
    {
        SetEntPropFloat(client, Prop_Send, "m_flFallVelocity", 1.0);
    }
    
    return Plugin_Stop;
}

// ============================================================================
// �����-����
// ============================================================================

public Action Command_AdminMenu(int client, int args)
{
    if(!IsValidClient(client))
        return Plugin_Handled;
    
    ShowAdminMenu(client);
    return Plugin_Handled;
}

void ShowAdminMenu(int client)
{
    if(!CheckCommandAccess(client, "sm_admin", ADMFLAG_GENERIC))
    {
        PrintToChat(client, " \x04[����]\x02 � ��� ��� ���� �������!");
        return;
    }
    
    Menu menu = new Menu(AdminMenu_Handler);
    menu.SetTitle("=== �����-���� ===");
    
    menu.AddItem("bots", "[BOT] ���������� ������");
    menu.AddItem("kick", "[KICK] ������� ������");
    menu.AddItem("slay", "[SLAY] ����� ������");
    menu.AddItem("slap", "[SLAP] ������� ������");
    menu.AddItem("freeze", "[FRZ] ���������� ������");
    menu.AddItem("burn", "[BURN] ������� ������");
    menu.AddItem("beacon", "[BCN] ���� �� ������");
    menu.AddItem("god", "[GOD] ���������� ������");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int AdminMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "bots"))
        {
            ShowBotsMenu(client);
        }
        else if(StrEqual(info, "kick"))
        {
            ShowKickMenu(client);
        }
        else if(StrEqual(info, "slay"))
        {
            ShowSlayMenu(client);
        }
        else if(StrEqual(info, "slap"))
        {
            ShowSlapMenu(client);
        }
        else if(StrEqual(info, "freeze"))
        {
            ShowAdminFreezeMenu(client);
        }
        else if(StrEqual(info, "burn"))
        {
            ShowBurnMenu(client);
        }
        else if(StrEqual(info, "beacon"))
        {
            ShowBeaconMenu(client);
        }
        else if(StrEqual(info, "god"))
        {
            ShowGodMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowMainMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowBotsMenu(int client)
{
    Menu menu = new Menu(BotsMenu_Handler);
    menu.SetTitle("=== ���������� ������ ===");
    
    menu.AddItem("add_1", "[+1] �������� 1 ����");
    menu.AddItem("add_5", "[+5] �������� 5 �����");
    menu.AddItem("add_10", "[+10] �������� 10 �����");
    menu.AddItem("kick_all", "[X] ������� ���� �����");
    menu.AddItem("add_t", "[T] �������� ���� � T");
    menu.AddItem("add_ct", "[CT] �������� ���� � CT");
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int BotsMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char info[32];
        menu.GetItem(param2, info, sizeof(info));
        
        if(StrEqual(info, "add_1"))
        {
            ServerCommand("bot_add");
            PrintToChat(client, " \x04[����]\x01 �������� 1 ���");
            ShowBotsMenu(client);
        }
        else if(StrEqual(info, "add_5"))
        {
            for(int i = 0; i < 5; i++)
            {
                ServerCommand("bot_add");
            }
            PrintToChat(client, " \x04[����]\x01 ��������� 5 �����");
            ShowBotsMenu(client);
        }
        else if(StrEqual(info, "add_10"))
        {
            for(int i = 0; i < 10; i++)
            {
                ServerCommand("bot_add");
            }
            PrintToChat(client, " \x04[����]\x01 ��������� 10 �����");
            ShowBotsMenu(client);
        }
        else if(StrEqual(info, "kick_all"))
        {
            ServerCommand("bot_kick");
            PrintToChat(client, " \x04[����]\x01 ��� ���� �������");
            ShowBotsMenu(client);
        }
        else if(StrEqual(info, "add_t"))
        {
            ServerCommand("bot_add_t");
            PrintToChat(client, " \x04[����]\x01 ��� �������� � ������� T");
            ShowBotsMenu(client);
        }
        else if(StrEqual(info, "add_ct"))
        {
            ServerCommand("bot_add_ct");
            PrintToChat(client, " \x04[����]\x01 ��� �������� � ������� CT");
            ShowBotsMenu(client);
        }
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowKickMenu(int client)
{
    Menu menu = new Menu(KickMenu_Handler);
    menu.SetTitle("=== ������� ������ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && i != client)
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[����]\x02 ��� ��������� �������!");
        ShowAdminMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int KickMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target))
        {
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            KickClient(target, "������ ���������������");
            PrintToChat(client, " \x04[����]\x01 �� ������� ������ \x03%s", targetName);
        }
        
        ShowKickMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowSlayMenu(int client)
{
    Menu menu = new Menu(SlayMenu_Handler);
    menu.SetTitle("=== ����� ������ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[����]\x02 ��� ����� �������!");
        ShowAdminMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int SlayMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            ForcePlayerSuicide(target);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            PrintToChat(client, " \x04[����]\x01 �� ����� ������ \x03%s", targetName);
            PrintToChatAll(" \x04[�����]\x02 %s \x01��� ���� ���������������", targetName);
        }
        
        ShowSlayMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowSlapMenu(int client)
{
    Menu menu = new Menu(SlapMenu_Handler);
    menu.SetTitle("=== ������� ������ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[����]\x02 ��� ����� �������!");
        ShowAdminMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int SlapMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            SlapPlayer(target, 20, true);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            PrintToChat(client, " \x04[����]\x01 �� ������� ������ \x03%s", targetName);
        }
        
        ShowSlapMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowAdminFreezeMenu(int client)
{
    Menu menu = new Menu(AdminFreezeMenu_Handler);
    menu.SetTitle("=== ���������� ������ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH], display[128];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            
            if(g_bFrozen[i])
                Format(display, sizeof(display), "%s [FROZEN]", name);
            else
                Format(display, sizeof(display), "%s", name);
            
            menu.AddItem(userid, display);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[����]\x02 ��� ����� �������!");
        ShowAdminMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int AdminFreezeMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            g_bFrozen[target] = !g_bFrozen[target];
            SetEntityMoveType(target, g_bFrozen[target] ? MOVETYPE_NONE : MOVETYPE_WALK);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            
            if(g_bFrozen[target])
            {
                PrintToChat(client, " \x04[����]\x01 �� ���������� ������ \x03%s", targetName);
                PrintToChat(target, " \x04[�����]\x02 �� ���� ���������� ���������������!");
            }
            else
            {
                PrintToChat(client, " \x04[����]\x01 �� ����������� ������ \x03%s", targetName);
                PrintToChat(target, " \x04[�����]\x04 �� ���� �����������!");
            }
        }
        
        ShowAdminFreezeMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowBurnMenu(int client)
{
    Menu menu = new Menu(BurnMenu_Handler);
    menu.SetTitle("=== ������� ������ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[����]\x02 ��� ����� �������!");
        ShowAdminMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int BurnMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            IgniteEntity(target, 10.0);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            PrintToChat(client, " \x04[����]\x01 �� �������� ������ \x03%s", targetName);
            PrintToChat(target, " \x04[�����]\x02 �� ���� ��������� ���������������!");
        }
        
        ShowBurnMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowBeaconMenu(int client)
{
    Menu menu = new Menu(BeaconMenu_Handler);
    menu.SetTitle("=== ���� �� ������ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            menu.AddItem(userid, name);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[����]\x02 ��� ����� �������!");
        ShowAdminMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int BeaconMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            CreateBeacon(target);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            PrintToChat(client, " \x04[����]\x01 ���� ������ �� ������ \x03%s", targetName);
        }
        
        ShowBeaconMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

void ShowGodMenu(int client)
{
    Menu menu = new Menu(GodMenu_Handler);
    menu.SetTitle("=== ���������� ������ ===");
    
    for(int i = 1; i <= MaxClients; i++)
    {
        if(IsClientInGame(i) && IsPlayerAlive(i))
        {
            char userid[12], name[MAX_NAME_LENGTH], display[128];
            IntToString(GetClientUserId(i), userid, sizeof(userid));
            GetClientName(i, name, sizeof(name));
            
            if(g_bGodMode[i])
                Format(display, sizeof(display), "%s [GOD]", name);
            else
                Format(display, sizeof(display), "%s", name);
            
            menu.AddItem(userid, display);
        }
    }
    
    if(menu.ItemCount == 0)
    {
        PrintToChat(client, " \x04[����]\x02 ��� ����� �������!");
        ShowAdminMenu(client);
        delete menu;
        return;
    }
    
    menu.ExitBackButton = true;
    menu.Display(client, MENU_TIME_FOREVER);
}

public int GodMenu_Handler(Menu menu, MenuAction action, int client, int param2)
{
    if(action == MenuAction_Select)
    {
        char userid[12];
        menu.GetItem(param2, userid, sizeof(userid));
        
        int target = GetClientOfUserId(StringToInt(userid));
        
        if(target && IsClientInGame(target) && IsPlayerAlive(target))
        {
            g_bGodMode[target] = !g_bGodMode[target];
            SetEntProp(target, Prop_Data, "m_takedamage", g_bGodMode[target] ? 0 : 2);
            
            char targetName[MAX_NAME_LENGTH];
            GetClientName(target, targetName, sizeof(targetName));
            
            if(g_bGodMode[target])
            {
                PrintToChat(client, " \x04[����]\x01 ���������� ������ ������ \x03%s", targetName);
                PrintToChat(target, " \x04[�����]\x04 ��� ������ ����������!");
            }
            else
            {
                PrintToChat(client, " \x04[����]\x01 ���������� ����� � ������ \x03%s", targetName);
                PrintToChat(target, " \x04[�����]\x02 ���������� �����!");
            }
        }
        
        ShowGodMenu(client);
    }
    else if(action == MenuAction_Cancel && param2 == MenuCancel_ExitBack)
    {
        ShowAdminMenu(client);
    }
    else if(action == MenuAction_End)
    {
        delete menu;
    }
    
    return 0;
}

// ============================================================================
// ��������������� �������
// ============================================================================

void RemoveWeaponSlot(int client, int slot)
{
    int weapon = GetPlayerWeaponSlot(client, slot);
    if(weapon != -1)
    {
        RemovePlayerItem(client, weapon);
        AcceptEntityInput(weapon, "Kill");
    }
}

bool IsValidClient(int client)
{
    return (client > 0 && client <= MaxClients && IsClientInGame(client) && !IsFakeClient(client));
}
