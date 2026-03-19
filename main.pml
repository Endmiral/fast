#define DIRECTIONS_QUANTITY 6
#define TRAFFIC_FREQUENCY 3

/*
Индексы (упрощённый вариант):
0 NS,
1 DE,
2 SD,
3 DN,
4 NE,
5 WN

Пересечения (по твоей картинке, только оставшиеся направления):
NS {DE, SD, DN, WN}
DE {NS, SD, NE, WN}
SD {NS, DE, DN, WN}
DN {NS, SD}
NE {DE, WN}
WN {NS, DE, SD, NE}
*/

mtype = {
    CHECK_TRAFFIC, YES_TRAFFIC, NO_TRAFFIC, NO_CHANGES, DECLINED,
    FREE, APPROVED
};

typedef Participant {
    chan controller_response;
    chan sensor_request;
    chan sensor_response;
    chan grant_channel;
};

Participant participants[DIRECTIONS_QUANTITY];
chan requestQ = [DIRECTIONS_QUANTITY] of { byte };

bool granted[DIRECTIONS_QUANTITY];
bool has_traffic[DIRECTIONS_QUANTITY];
bool controller_active[DIRECTIONS_QUANTITY];

inline is_safe(d, g0, g1, g2, g3, g4, g5, res) {
    res = true;
    if
    :: d == 0 -> res = !(g1 || g2 || g3 || g5) /* NS */
    :: d == 1 -> res = !(g0 || g2 || g4 || g5) /* DE */
    :: d == 2 -> res = !(g0 || g1 || g3 || g5) /* SD */
    :: d == 3 -> res = !(g0 || g2)             /* DN */
    :: d == 4 -> res = !(g1 || g5)             /* NE */
    :: d == 5 -> res = !(g0 || g1 || g2 || g4) /* WN */
    fi;
}

proctype REQUEST_QUEUE_ARBITER() {
    byte dir;
    mtype msg;
    bool ok;
    do
    ::
        requestQ ? dir;
        atomic {
            is_safe(dir, granted[0], granted[1], granted[2],
                           granted[3], granted[4], granted[5], ok);
            if
            :: ok ->
                granted[dir] = true;
                participants[dir].grant_channel ! APPROVED;
                participants[dir].controller_response ? msg;
                granted[dir] = false;
            :: else ->
                participants[dir].grant_channel ! DECLINED
            fi;
        }
    od;
}

inline CONTROLLER(ID) {
    mtype sensor_msg;
    mtype approve_msg;
    bool requested = false;
    byte wait_counter = 0;
    byte WAIT_LIMIT = 10;
    controller_active[ID] = true;
   
    do
    ::
        participants[ID].sensor_request ! CHECK_TRAFFIC;
        participants[ID].sensor_response ? sensor_msg;
        if
        :: sensor_msg == YES_TRAFFIC && !requested ->
            has_traffic[ID] = true;
            requestQ ! ID;
            requested = true;
            wait_counter = 0;
           
        :: sensor_msg == NO_TRAFFIC ->
            if :: requested -> requested = false; has_traffic[ID] = false; fi;
            wait_counter = 0;
        fi;
       
        if :: requested ->
            if
            :: participants[ID].grant_channel ? [approve_msg] ->
                if
                :: approve_msg == APPROVED ->
                    participants[ID].controller_response ! FREE;
                    requested = false;
                    has_traffic[ID] = false;
                :: approve_msg == DECLINED ->
                    requested = false;
                fi;
            :: else ->
                wait_counter++;
                if :: wait_counter > WAIT_LIMIT ->
                    requested = false;
                    has_traffic[ID] = false;
                fi;
            fi;
        :: else -> skip;
        fi;
       
        controller_active[ID] = true;
    od;
}

inline SENSOR(ID) {
    mtype msg;
    byte counter = 0;
    do
    ::
        participants[ID].sensor_request ? msg;
        if
        :: msg == CHECK_TRAFFIC ->
            if
            :: counter < TRAFFIC_FREQUENCY ->
                participants[ID].sensor_response ! NO_TRAFFIC;
                counter++
            :: else ->
                participants[ID].sensor_response ! YES_TRAFFIC;
                counter = 0
            fi
        :: msg == NO_CHANGES ->
            participants[ID].sensor_response ! YES_TRAFFIC
        fi;
    od;
}

/* ==================== ПРОЦЕССЫ ==================== */
proctype NS_CONTROLLER() { CONTROLLER(0) }
proctype DE_CONTROLLER() { CONTROLLER(1) }
proctype SD_CONTROLLER() { CONTROLLER(2) }
proctype DN_CONTROLLER() { CONTROLLER(3) }
proctype NE_CONTROLLER() { CONTROLLER(4) }
proctype WN_CONTROLLER() { CONTROLLER(5) }

proctype NS_SENSOR() { SENSOR(0) }
proctype DE_SENSOR() { SENSOR(1) }
proctype SD_SENSOR() { SENSOR(2) }
proctype DN_SENSOR() { SENSOR(3) }
proctype NE_SENSOR() { SENSOR(4) }
proctype WN_SENSOR() { SENSOR(5) }

/* ==================== КАНАЛЫ (только 6) ==================== */
chan NS_CONTROLLER_RESPONSE = [0] of { mtype }; chan NS_SENSOR_REQUEST = [0] of { mtype }; chan NS_SENSOR_RESPONSE = [0] of { mtype }; chan NS_GRANT_CHANNEL = [0] of { mtype };
chan DE_CONTROLLER_RESPONSE = [0] of { mtype }; chan DE_SENSOR_REQUEST = [0] of { mtype }; chan DE_SENSOR_RESPONSE = [0] of { mtype }; chan DE_GRANT_CHANNEL = [0] of { mtype };
chan SD_CONTROLLER_RESPONSE = [0] of { mtype }; chan SD_SENSOR_REQUEST = [0] of { mtype }; chan SD_SENSOR_RESPONSE = [0] of { mtype }; chan SD_GRANT_CHANNEL = [0] of { mtype };
chan DN_CONTROLLER_RESPONSE = [0] of { mtype }; chan DN_SENSOR_REQUEST = [0] of { mtype }; chan DN_SENSOR_RESPONSE = [0] of { mtype }; chan DN_GRANT_CHANNEL = [0] of { mtype };
chan NE_CONTROLLER_RESPONSE = [0] of { mtype }; chan NE_SENSOR_REQUEST = [0] of { mtype }; chan NE_SENSOR_RESPONSE = [0] of { mtype }; chan NE_GRANT_CHANNEL = [0] of { mtype };
chan WN_CONTROLLER_RESPONSE = [0] of { mtype }; chan WN_SENSOR_REQUEST = [0] of { mtype }; chan WN_SENSOR_RESPONSE = [0] of { mtype }; chan WN_GRANT_CHANNEL = [0] of { mtype };

init {
    byte i = 0;
    do
    :: i < DIRECTIONS_QUANTITY ->
        granted[i] = false;
        has_traffic[i] = false;
        controller_active[i] = false;
        i++
    :: else -> break
    od;

    /* привязка каналов */
    participants[0].controller_response = NS_CONTROLLER_RESPONSE; participants[0].sensor_request = NS_SENSOR_REQUEST; participants[0].sensor_response = NS_SENSOR_RESPONSE; participants[0].grant_channel = NS_GRANT_CHANNEL;
    participants[1].controller_response = DE_CONTROLLER_RESPONSE; participants[1].sensor_request = DE_SENSOR_REQUEST; participants[1].sensor_response = DE_SENSOR_RESPONSE; participants[1].grant_channel = DE_GRANT_CHANNEL;
    participants[2].controller_response = SD_CONTROLLER_RESPONSE; participants[2].sensor_request = SD_SENSOR_REQUEST; participants[2].sensor_response = SD_SENSOR_RESPONSE; participants[2].grant_channel = SD_GRANT_CHANNEL;
    participants[3].controller_response = DN_CONTROLLER_RESPONSE; participants[3].sensor_request = DN_SENSOR_REQUEST; participants[3].sensor_response = DN_SENSOR_RESPONSE; participants[3].grant_channel = DN_GRANT_CHANNEL;
    participants[4].controller_response = NE_CONTROLLER_RESPONSE; participants[4].sensor_request = NE_SENSOR_REQUEST; participants[4].sensor_response = NE_SENSOR_RESPONSE; participants[4].grant_channel = NE_GRANT_CHANNEL;
    participants[5].controller_response = WN_CONTROLLER_RESPONSE; participants[5].sensor_request = WN_SENSOR_REQUEST; participants[5].sensor_response = WN_SENSOR_RESPONSE; participants[5].grant_channel = WN_GRANT_CHANNEL;

    run REQUEST_QUEUE_ARBITER();

    run NS_CONTROLLER(); run NS_SENSOR();
    run DE_CONTROLLER(); run DE_SENSOR();
    run SD_CONTROLLER(); run SD_SENSOR();
    run DN_CONTROLLER(); run DN_SENSOR();
    run NE_CONTROLLER(); run NE_SENSOR();
    run WN_CONTROLLER(); run WN_SENSOR();
}

/* ==================== LTL (только 6 направлений) ==================== */
ltl NS_LIVENESS { [] ( has_traffic[0] -> <> granted[0] ) }
ltl DE_LIVENESS { [] ( has_traffic[1] -> <> granted[1] ) }
ltl SD_LIVENESS { [] ( has_traffic[2] -> <> granted[2] ) }
ltl DN_LIVENESS { [] ( has_traffic[3] -> <> granted[3] ) }
ltl NE_LIVENESS { [] ( has_traffic[4] -> <> granted[4] ) }
ltl WN_LIVENESS { [] ( has_traffic[5] -> <> granted[5] ) }

ltl NS_SAFETY { [] !( granted[0] && (granted[1] || granted[2] || granted[3] || granted[5]) ) }
ltl DE_SAFETY { [] !( granted[1] && (granted[0] || granted[2] || granted[4] || granted[5]) ) }
ltl SD_SAFETY { [] !( granted[2] && (granted[0] || granted[1] || granted[3] || granted[5]) ) }
ltl DN_SAFETY { [] !( granted[3] && (granted[0] || granted[2]) ) }
ltl NE_SAFETY { [] !( granted[4] && (granted[1] || granted[5]) ) }
ltl WN_SAFETY { [] !( granted[5] && (granted[0] || granted[1] || granted[2] || granted[4]) ) }

ltl NS_FAIRNESS { [] ( <> has_traffic[0] -> <> granted[0] ) }
ltl DE_FAIRNESS { [] ( <> has_traffic[1] -> <> granted[1] ) }
ltl SD_FAIRNESS { [] ( <> has_traffic[2] -> <> granted[2] ) }
ltl DN_FAIRNESS { [] ( <> has_traffic[3] -> <> granted[3] ) }
ltl NE_FAIRNESS { [] ( <> has_traffic[4] -> <> granted[4] ) }
ltl WN_FAIRNESS { [] ( <> has_traffic[5] -> <> granted[5] ) }

ltl WN_CONTROLLER_LIVE { [] <> controller_active[5] }
