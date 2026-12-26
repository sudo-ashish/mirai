/*
 * Mirai: Lightweight BlueZ D-Bus Pairing & Service Authorization Agent
 * Zero-CPU sd-bus daemon exporting /org/mirai/BluetoothAgent (org.bluez.Agent1)
 */

#include <errno.h>
#include <inttypes.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <systemd/sd-bus.h>

#define BLUEZ_SERVICE "org.bluez"
#define AGENT_MANAGER_PATH "/org/bluez"
#define AGENT_MANAGER_IFACE "org.bluez.AgentManager1"
#define AGENT_PATH "/org/mirai/BluetoothAgent"
#define AGENT_IFACE "org.bluez.Agent1"
#define AGENT_CAPABILITY "DisplayYesNo"

static volatile sig_atomic_t running = 1;

static void handle_signal(int sig) {
    (void)sig;
    running = 0;
}

static void mac_from_path(const char *path, char *out, size_t out_sz) {
    const char *slash = path ? strrchr(path, '/') : NULL;
    const char *tail = slash ? slash + 1 : (path ? path : "");
    if (strncmp(tail, "dev_", 4) == 0) {
        tail += 4;
    }
    size_t i = 0;
    for (; tail[i] && i + 1 < out_sz; i++) {
        out[i] = (tail[i] == '_') ? ':' : tail[i];
    }
    out[i] = '\0';
}

static void emit_event(const char *event_name, const char *addr, const char *code) {
    if (addr && code) {
        printf("{\"event\":\"%s\",\"address\":\"%s\",\"code\":\"%s\"}\n", event_name, addr, code);
    } else if (addr) {
        printf("{\"event\":\"%s\",\"address\":\"%s\"}\n", event_name, addr);
    } else {
        printf("{\"event\":\"%s\"}\n", event_name);
    }
    fflush(stdout);
}

static int method_empty_ok(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    (void)ret_error;
    return sd_bus_reply_method_return(m, "");
}

static int method_request_pin_code(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    (void)ret_error;
    const char *dev = NULL;
    char addr[64] = {0};
    if (sd_bus_message_read(m, "o", &dev) >= 0 && dev) {
        mac_from_path(dev, addr, sizeof(addr));
        emit_event("pin_request", addr, NULL);
    }
    return sd_bus_reply_method_return(m, "s", "0000");
}

static int method_display_pin_code(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    (void)ret_error;
    const char *dev = NULL;
    const char *pincode = NULL;
    char addr[64] = {0};
    if (sd_bus_message_read(m, "os", &dev, &pincode) >= 0 && dev && pincode) {
        mac_from_path(dev, addr, sizeof(addr));
        emit_event("passkey", addr, pincode);
    }
    return sd_bus_reply_method_return(m, "");
}

static int method_request_passkey(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    (void)ret_error;
    const char *dev = NULL;
    char addr[64] = {0};
    if (sd_bus_message_read(m, "o", &dev) >= 0 && dev) {
        mac_from_path(dev, addr, sizeof(addr));
        emit_event("passkey_request", addr, NULL);
    }
    return sd_bus_reply_method_return(m, "u", (uint32_t)0);
}

static int method_display_passkey(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    (void)ret_error;
    const char *dev = NULL;
    uint32_t passkey = 0;
    uint16_t entered = 0;
    if (sd_bus_message_read(m, "ouq", &dev, &passkey, &entered) >= 0 && dev && entered == 0) {
        char addr[64] = {0};
        char code[16] = {0};
        mac_from_path(dev, addr, sizeof(addr));
        snprintf(code, sizeof(code), "%06" PRIu32, passkey);
        emit_event("passkey", addr, code);
    }
    return sd_bus_reply_method_return(m, "");
}

static int method_request_confirmation(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    (void)ret_error;
    const char *dev = NULL;
    uint32_t passkey = 0;
    if (sd_bus_message_read(m, "ou", &dev, &passkey) >= 0 && dev) {
        char addr[64] = {0};
        char code[16] = {0};
        mac_from_path(dev, addr, sizeof(addr));
        snprintf(code, sizeof(code), "%06" PRIu32, passkey);
        emit_event("confirm", addr, code);
    }
    return sd_bus_reply_method_return(m, "");
}

static int method_request_authorization(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    (void)ret_error;
    const char *dev = NULL;
    if (sd_bus_message_read(m, "o", &dev) >= 0 && dev) {
        char addr[64] = {0};
        mac_from_path(dev, addr, sizeof(addr));
        emit_event("authorize", addr, NULL);
    }
    return sd_bus_reply_method_return(m, "");
}

static int method_authorize_service(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    (void)ret_error;
    const char *dev = NULL;
    const char *uuid = NULL;
    (void)sd_bus_message_read(m, "os", &dev, &uuid);
    return sd_bus_reply_method_return(m, "");
}

static const sd_bus_vtable agent_vtable[] = {
    SD_BUS_VTABLE_START(0),
    SD_BUS_METHOD("Release", "", "", method_empty_ok, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("RequestPinCode", "o", "s", method_request_pin_code, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("DisplayPinCode", "os", "", method_display_pin_code, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("RequestPasskey", "o", "u", method_request_passkey, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("DisplayPasskey", "ouq", "", method_display_passkey, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("RequestConfirmation", "ou", "", method_request_confirmation, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("RequestAuthorization", "o", "", method_request_authorization, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("AuthorizeService", "os", "", method_authorize_service, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("Cancel", "", "", method_empty_ok, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_VTABLE_END
};

static void register_agent(sd_bus *bus) {
    sd_bus_error err = SD_BUS_ERROR_NULL;
    int r = sd_bus_call_method(
        bus,
        BLUEZ_SERVICE,
        AGENT_MANAGER_PATH,
        AGENT_MANAGER_IFACE,
        "RegisterAgent",
        &err,
        NULL,
        "os",
        AGENT_PATH,
        AGENT_CAPABILITY
    );
    if (r < 0 && !(err.name && strstr(err.name, "AlreadyExists"))) {
        sd_bus_error_free(&err);
        emit_event("agent_offline", NULL, NULL);
        return;
    }
    sd_bus_error_free(&err);

    r = sd_bus_call_method(
        bus,
        BLUEZ_SERVICE,
        AGENT_MANAGER_PATH,
        AGENT_MANAGER_IFACE,
        "RequestDefaultAgent",
        &err,
        NULL,
        "o",
        AGENT_PATH
    );
    sd_bus_error_free(&err);
    (void)r;

    emit_event("agent_ready", NULL, NULL);
}

static int on_name_owner_changed(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)ret_error;
    sd_bus *bus = (sd_bus *)userdata;
    const char *name = NULL;
    const char *old_owner = NULL;
    const char *new_owner = NULL;

    if (sd_bus_message_read(m, "sss", &name, &old_owner, &new_owner) >= 0 && name) {
        if (strcmp(name, BLUEZ_SERVICE) == 0) {
            if (new_owner && new_owner[0] != '\0') {
                register_agent(bus);
            } else {
                emit_event("agent_offline", NULL, NULL);
            }
        }
    }
    return 0;
}

int main(void) {
    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = handle_signal;
    sigaction(SIGTERM, &sa, NULL);
    sigaction(SIGINT, &sa, NULL);

    sd_bus *bus = NULL;
    sd_bus_slot *vtable_slot = NULL;
    sd_bus_slot *match_slot = NULL;

    int r = sd_bus_open_system(&bus);
    if (r < 0) {
        fprintf(stderr, "Failed to connect to system D-Bus: %s\n", strerror(-r));
        return 1;
    }

    r = sd_bus_add_object_vtable(bus, &vtable_slot, AGENT_PATH, AGENT_IFACE, agent_vtable, NULL);
    if (r < 0) {
        fprintf(stderr, "Failed to register agent vtable: %s\n", strerror(-r));
        sd_bus_unref(bus);
        return 1;
    }

    r = sd_bus_add_match(
        bus,
        &match_slot,
        "type='signal',sender='org.freedesktop.DBus',path='/org/freedesktop/DBus',interface='org.freedesktop.DBus',member='NameOwnerChanged',arg0='org.bluez'",
        on_name_owner_changed,
        bus
    );
    if (r < 0) {
        fprintf(stderr, "mirai-bluetooth-agent: sd_bus_add_match failed: %s\n", strerror(-r));
    }

    register_agent(bus);

    while (running) {
        while ((r = sd_bus_process(bus, NULL)) > 0) {
        }
        if (r < 0) {
            if (r == -EINTR) continue;
            break;
        }
        if (!running) break;
        r = sd_bus_wait(bus, (uint64_t)1000000);
        if (r < 0 && r != -EINTR) {
            break;
        }
    }

    sd_bus_error err = SD_BUS_ERROR_NULL;
    sd_bus_call_method(
        bus,
        BLUEZ_SERVICE,
        AGENT_MANAGER_PATH,
        AGENT_MANAGER_IFACE,
        "UnregisterAgent",
        &err,
        NULL,
        "o",
        AGENT_PATH
    );
    sd_bus_error_free(&err);

    sd_bus_slot_unref(match_slot);
    sd_bus_slot_unref(vtable_slot);
    sd_bus_unref(bus);
    return 0;
}
