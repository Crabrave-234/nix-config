#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <pipewire/pipewire.h>
#include <pipewire/extensions/metadata.h>
#include <spa/param/param.h>
#include <spa/param/props.h>
#include <spa/pod/iter.h>
#include <spa/pod/parser.h>
#include <spa/utils/defs.h>
#include <spa/utils/list.h>
#include <spa/utils/result.h>

#define DEFAULT_MUTE_LED "/sys/class/leds/platform::mute/brightness"
#define DEFAULT_MIC_LED  "/sys/class/leds/platform::micmute/brightness"

struct led {
	const char *path;
	int fd;
	int last_value;
	bool dry_run;
};

struct route_entry {
	struct spa_list link;
	int32_t device;
	uint32_t direction;
	int muted;
};

struct device_entry {
	struct spa_list link;
	struct state *state;
	uint32_t id;
	struct pw_proxy *proxy;
	struct spa_hook device_listener;
	struct spa_hook proxy_listener;
	struct spa_list routes;
};

struct node_entry {
	struct spa_list link;
	struct state *state;
	uint32_t id;
	char *name;
	uint32_t direction;
	uint32_t device_id;
	int32_t card_profile_device;
	struct pw_proxy *proxy;
	struct spa_hook node_listener;
	struct spa_hook proxy_listener;
	int muted;
	bool has_props;
};

struct state {
	struct pw_main_loop *loop;
	struct pw_context *context;
	struct pw_core *core;
	struct pw_registry *registry;

	struct spa_hook core_listener;
	struct spa_hook registry_listener;

	struct pw_proxy *metadata_proxy;
	uint32_t metadata_id;
	struct spa_hook metadata_listener;
	struct spa_hook metadata_proxy_listener;

	struct spa_list nodes;
	struct spa_list devices;

	char *default_sink;
	char *default_source;

	struct led mute_led;
	struct led mic_led;

	int exit_code;
};

static bool parse_u32(const char *s, uint32_t *out)
{
	if (!s || !*s)
		return false;
	char *end = NULL;
	errno = 0;
	unsigned long v = strtoul(s, &end, 10);
	if (errno != 0 || end == s || *end != '\0' || v > UINT32_MAX)
		return false;
	*out = (uint32_t)v;
	return true;
}

static bool parse_i32(const char *s, int32_t *out)
{
	if (!s || !*s)
		return false;
	char *end = NULL;
	errno = 0;
	long v = strtol(s, &end, 10);
	if (errno != 0 || end == s || *end != '\0' || v < INT32_MIN || v > INT32_MAX)
		return false;
	*out = (int32_t)v;
	return true;
}

static bool led_write(struct led *led, int value)
{
	if (value < 0 || value == led->last_value)
		return true;

	if (led->dry_run) {
		fprintf(stdout, "%s -> %d\n", led->path, value);
		fflush(stdout);
		led->last_value = value;
		return true;
	}

	char c = value ? '1' : '0';
	for (int attempt = 0; attempt < 2; attempt++) {
		if (led->fd < 0) {
			led->fd = open(led->path, O_WRONLY | O_CLOEXEC);
			if (led->fd < 0) {
				fprintf(stderr, "msi-mute-leds: open(%s): %s\n",
					led->path, strerror(errno));
				return false;
			}
		}

		ssize_t n = pwrite(led->fd, &c, 1, 0);
		if (n == 1) {
			led->last_value = value;
			return true;
		}

		fprintf(stderr, "msi-mute-leds: pwrite(%s): %s\n",
			led->path, n < 0 ? strerror(errno) : "short write");
		close(led->fd);
		led->fd = -1;
	}

	return false;
}

static void led_close(struct led *led)
{
	if (led->fd >= 0) {
		close(led->fd);
		led->fd = -1;
	}
}

static int find_route_mute(const struct state *s, uint32_t device_id,
			   int32_t card_profile_device, uint32_t direction)
{
	if (device_id == SPA_ID_INVALID || card_profile_device < 0)
		return -1;

	const struct device_entry *d;
	spa_list_for_each(d, &s->devices, link) {
		if (d->id != device_id)
			continue;
		const struct route_entry *r;
		spa_list_for_each(r, &d->routes, link) {
			if (r->device == card_profile_device &&
			    r->direction == direction)
				return r->muted;
		}
		break;
	}

	return -1;
}

static int find_default_mute(const struct state *s, const char *target_name)
{
	if (!target_name || target_name[0] == '\0')
		return 0;

	const struct node_entry *n;
	spa_list_for_each(n, &s->nodes, link) {
		if (!n->name || strcmp(n->name, target_name) != 0)
			continue;

		int route_muted = find_route_mute(s, n->device_id,
						  n->card_profile_device,
						  n->direction);
		if (route_muted >= 0)
			return route_muted;

		return n->muted;
	}

	return -1;
}

static void sync_leds(struct state *s)
{
	int sink_muted = find_default_mute(s, s->default_sink);
	int source_muted = find_default_mute(s, s->default_source);

	if (sink_muted >= 0)
		led_write(&s->mute_led, sink_muted);
	if (source_muted >= 0)
		led_write(&s->mic_led, source_muted);
}

/* Extract the string value of "name" from WirePlumber metadata JSON like {"name":"..."}. */
static char *parse_json_name(const char *json)
{
	if (!json)
		return NULL;

	const char *p = json;
	while ((p = strstr(p, "\"name\"")) != NULL) {
		p += 6;
		while (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n')
			p++;
		if (*p != ':')
			continue;
		p++;
		while (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n')
			p++;
		if (*p != '"')
			return NULL;
		p++;

		size_t cap = strlen(p) + 1;
		char *out = malloc(cap);
		if (!out)
			return NULL;

		size_t len = 0;
		while (*p && *p != '"') {
			if (*p == '\\' && p[1] != '\0')
				p++;
			out[len++] = *p++;
		}
		if (*p != '"') {
			free(out);
			return NULL;
		}
		out[len] = '\0';
		return out;
	}

	return NULL;
}

static void set_default_name(char **slot, const char *value)
{
	char *next = parse_json_name(value);
	free(*slot);
	*slot = next;
}

static void update_node_device_props(struct node_entry *n,
				     const struct spa_dict *props)
{
	if (!props)
		return;

	const char *dev_id_str = spa_dict_lookup(props, PW_KEY_DEVICE_ID);
	uint32_t dev_id = SPA_ID_INVALID;
	if (dev_id_str && parse_u32(dev_id_str, &dev_id))
		n->device_id = dev_id;

	const char *cp_dev_str = spa_dict_lookup(props, "card.profile.device");
	int32_t cp_dev = -1;
	if (cp_dev_str && parse_i32(cp_dev_str, &cp_dev))
		n->card_profile_device = cp_dev;
}

static void on_device_param(void *data, int seq, uint32_t id, uint32_t index,
			    uint32_t next, const struct spa_pod *param)
{
	(void)seq;
	(void)index;
	(void)next;

	struct device_entry *d = data;
	if (id != SPA_PARAM_Route || !param)
		return;

	if (!spa_pod_is_object_type(param, SPA_TYPE_OBJECT_ParamRoute))
		return;

	const struct spa_pod_prop *prop_dir =
		spa_pod_find_prop(param, NULL, SPA_PARAM_ROUTE_direction);
	const struct spa_pod_prop *prop_dev =
		spa_pod_find_prop(param, NULL, SPA_PARAM_ROUTE_device);
	const struct spa_pod_prop *prop_props =
		spa_pod_find_prop(param, NULL, SPA_PARAM_ROUTE_props);
	if (!prop_dir || !prop_dev || !prop_props)
		return;

	uint32_t direction = 0;
	int32_t route_dev = -1;
	if (spa_pod_get_id(&prop_dir->value, &direction) < 0)
		return;
	if (spa_pod_get_int(&prop_dev->value, &route_dev) < 0)
		return;

	if (!spa_pod_is_object_type(&prop_props->value, SPA_TYPE_OBJECT_Props))
		return;

	const struct spa_pod_prop *prop_mute =
		spa_pod_find_prop(&prop_props->value, NULL, SPA_PROP_mute);
	if (!prop_mute)
		return;

	bool muted = false;
	if (spa_pod_get_bool(&prop_mute->value, &muted) < 0)
		return;

	int val = muted ? 1 : 0;

	struct route_entry *r;
	spa_list_for_each(r, &d->routes, link) {
		if (r->device == route_dev && r->direction == direction) {
			if (r->muted != val) {
				r->muted = val;
				sync_leds(d->state);
			}
			return;
		}
	}

	r = calloc(1, sizeof(*r));
	if (!r)
		return;
	r->device = route_dev;
	r->direction = direction;
	r->muted = val;
	spa_list_append(&d->routes, &r->link);
	sync_leds(d->state);
}

static void on_device_info(void *data, const struct pw_device_info *info)
{
	struct device_entry *d = data;
	if (!info || !(info->change_mask & PW_DEVICE_CHANGE_MASK_PARAMS))
		return;

	for (uint32_t i = 0; i < info->n_params; i++) {
		if (info->params[i].id == SPA_PARAM_Route &&
		    (info->params[i].flags & SPA_PARAM_INFO_READ)) {
			pw_device_enum_params((struct pw_device *)d->proxy, 0,
					      SPA_PARAM_Route, 0, UINT32_MAX, NULL);
			break;
		}
	}
}

static const struct pw_device_events device_events = {
	PW_VERSION_DEVICE_EVENTS,
	.info = on_device_info,
	.param = on_device_param,
};

static void device_free(struct device_entry *d)
{
	struct route_entry *r, *tmp;
	spa_list_for_each_safe(r, tmp, &d->routes, link) {
		spa_list_remove(&r->link);
		free(r);
	}
	spa_list_remove(&d->link);
	spa_hook_remove(&d->device_listener);
	spa_hook_remove(&d->proxy_listener);
	free(d);
}

static void on_device_proxy_destroy(void *data)
{
	struct device_entry *d = data;
	d->proxy = NULL;
	device_free(d);
}

static const struct pw_proxy_events device_proxy_events = {
	PW_VERSION_PROXY_EVENTS,
	.destroy = on_device_proxy_destroy,
};

static void on_node_param(void *data, int seq, uint32_t id, uint32_t index,
			  uint32_t next, const struct spa_pod *param)
{
	(void)seq;
	(void)index;
	(void)next;

	struct node_entry *n = data;
	if (id != SPA_PARAM_Props || !param)
		return;

	if (!spa_pod_is_object_type(param, SPA_TYPE_OBJECT_Props))
		return;

	const struct spa_pod_prop *prop =
		spa_pod_find_prop(param, NULL, SPA_PROP_mute);
	if (!prop)
		return;

	bool muted = false;
	if (spa_pod_get_bool(&prop->value, &muted) < 0)
		return;

	n->has_props = true;
	int val = muted ? 1 : 0;
	if (n->muted != val) {
		n->muted = val;
		sync_leds(n->state);
	}
}

static void on_node_info(void *data, const struct pw_node_info *info)
{
	struct node_entry *n = data;
	if (!info)
		return;

	if (info->change_mask & PW_NODE_CHANGE_MASK_PROPS) {
		uint32_t old_dev = n->device_id;
		int32_t old_cp = n->card_profile_device;
		update_node_device_props(n, info->props);
		if (n->device_id != old_dev || n->card_profile_device != old_cp)
			sync_leds(n->state);
	}

	if (n->has_props)
		return;

	for (uint32_t i = 0; i < info->n_params; i++) {
		if (info->params[i].id == SPA_PARAM_Props &&
		    (info->params[i].flags & SPA_PARAM_INFO_READ)) {
			pw_node_enum_params((struct pw_node *)n->proxy, 0,
					    SPA_PARAM_Props, 0, UINT32_MAX, NULL);
			break;
		}
	}
}

static const struct pw_node_events node_events = {
	PW_VERSION_NODE_EVENTS,
	.info = on_node_info,
	.param = on_node_param,
};

static void node_free(struct node_entry *n)
{
	spa_list_remove(&n->link);
	spa_hook_remove(&n->node_listener);
	spa_hook_remove(&n->proxy_listener);
	free(n->name);
	free(n);
}

static void on_node_proxy_destroy(void *data)
{
	struct node_entry *n = data;
	n->proxy = NULL;
	node_free(n);
}

static const struct pw_proxy_events node_proxy_events = {
	PW_VERSION_PROXY_EVENTS,
	.destroy = on_node_proxy_destroy,
};

static int on_metadata_property(void *data, uint32_t subject, const char *key,
				const char *type, const char *value)
{
	(void)type;

	struct state *s = data;
	if (subject != PW_ID_CORE)
		return 0;

	if (!key) {
		free(s->default_sink);
		free(s->default_source);
		s->default_sink = NULL;
		s->default_source = NULL;
		sync_leds(s);
	} else if (strcmp(key, "default.audio.sink") == 0) {
		set_default_name(&s->default_sink, value);
		sync_leds(s);
	} else if (strcmp(key, "default.audio.source") == 0) {
		set_default_name(&s->default_source, value);
		sync_leds(s);
	}

	return 0;
}

static const struct pw_metadata_events metadata_events = {
	PW_VERSION_METADATA_EVENTS,
	.property = on_metadata_property,
};

static void on_metadata_proxy_destroy(void *data)
{
	struct state *s = data;
	spa_hook_remove(&s->metadata_listener);
	spa_hook_remove(&s->metadata_proxy_listener);
	s->metadata_proxy = NULL;
	s->metadata_id = SPA_ID_INVALID;
}

static const struct pw_proxy_events metadata_proxy_events = {
	PW_VERSION_PROXY_EVENTS,
	.destroy = on_metadata_proxy_destroy,
};

static bool node_direction_from_class(const char *media_class,
				      uint32_t *direction_out)
{
	if (!media_class)
		return false;

	if (strcmp(media_class, "Audio/Sink") == 0 ||
	    strncmp(media_class, "Audio/Sink/", 11) == 0) {
		*direction_out = SPA_DIRECTION_OUTPUT;
		return true;
	}
	if (strcmp(media_class, "Audio/Source") == 0 ||
	    strncmp(media_class, "Audio/Source/", 13) == 0) {
		*direction_out = SPA_DIRECTION_INPUT;
		return true;
	}

	return false;
}

static void on_registry_global(void *data, uint32_t id, uint32_t permissions,
			       const char *type, uint32_t version,
			       const struct spa_dict *props)
{
	(void)permissions;

	struct state *s = data;
	if (!props)
		return;

	if (strcmp(type, PW_TYPE_INTERFACE_Metadata) == 0) {
		const char *meta_name = spa_dict_lookup(props, PW_KEY_METADATA_NAME);
		if (!meta_name || strcmp(meta_name, "default") != 0)
			return;
		if (s->metadata_proxy)
			return;

		struct pw_proxy *proxy = pw_registry_bind(
			s->registry, id, type, PW_VERSION_METADATA, 0);
		if (!proxy)
			return;

		s->metadata_proxy = proxy;
		s->metadata_id = id;
		pw_proxy_add_listener(proxy, &s->metadata_proxy_listener,
				      &metadata_proxy_events, s);
		pw_metadata_add_listener((struct pw_metadata *)proxy,
					 &s->metadata_listener,
					 &metadata_events, s);
		return;
	}

	if (strcmp(type, PW_TYPE_INTERFACE_Device) == 0) {
		const char *media_class = spa_dict_lookup(props, PW_KEY_MEDIA_CLASS);
		if (!media_class || strncmp(media_class, "Audio/", 6) != 0)
			return;

		uint32_t bind_version =
			version < PW_VERSION_DEVICE ? version : PW_VERSION_DEVICE;
		struct pw_proxy *proxy = pw_registry_bind(
			s->registry, id, type, bind_version, 0);
		if (!proxy)
			return;

		struct device_entry *d = calloc(1, sizeof(*d));
		if (!d) {
			pw_proxy_destroy(proxy);
			return;
		}

		d->state = s;
		d->id = id;
		d->proxy = proxy;
		spa_list_init(&d->routes);

		spa_list_append(&s->devices, &d->link);
		pw_proxy_add_listener(proxy, &d->proxy_listener,
				      &device_proxy_events, d);
		pw_device_add_listener((struct pw_device *)proxy,
				       &d->device_listener,
				       &device_events, d);

		uint32_t params[] = { SPA_PARAM_Route };
		pw_device_subscribe_params((struct pw_device *)proxy, params, 1);
		return;
	}

	if (strcmp(type, PW_TYPE_INTERFACE_Node) == 0) {
		const char *media_class = spa_dict_lookup(props, PW_KEY_MEDIA_CLASS);
		const char *node_name = spa_dict_lookup(props, PW_KEY_NODE_NAME);
		uint32_t direction = 0;
		if (!node_name || !node_direction_from_class(media_class, &direction))
			return;

		uint32_t bind_version =
			version < PW_VERSION_NODE ? version : PW_VERSION_NODE;
		struct pw_proxy *proxy = pw_registry_bind(
			s->registry, id, type, bind_version, 0);
		if (!proxy)
			return;

		struct node_entry *n = calloc(1, sizeof(*n));
		if (!n) {
			pw_proxy_destroy(proxy);
			return;
		}

		n->state = s;
		n->id = id;
		n->name = strdup(node_name);
		if (!n->name) {
			free(n);
			pw_proxy_destroy(proxy);
			return;
		}
		n->direction = direction;
		n->device_id = SPA_ID_INVALID;
		n->card_profile_device = -1;
		n->proxy = proxy;
		n->muted = -1;
		update_node_device_props(n, props);

		spa_list_append(&s->nodes, &n->link);
		pw_proxy_add_listener(proxy, &n->proxy_listener,
				      &node_proxy_events, n);
		pw_node_add_listener((struct pw_node *)proxy, &n->node_listener,
				     &node_events, n);

		uint32_t params[] = { SPA_PARAM_Props };
		pw_node_subscribe_params((struct pw_node *)proxy, params, 1);
	}
}

static void on_registry_global_remove(void *data, uint32_t id)
{
	struct state *s = data;

	if (s->metadata_proxy && id == s->metadata_id) {
		pw_proxy_destroy(s->metadata_proxy);
		return;
	}

	struct node_entry *n, *ntmp;
	spa_list_for_each_safe(n, ntmp, &s->nodes, link) {
		if (n->id == id) {
			pw_proxy_destroy(n->proxy);
			sync_leds(s);
			return;
		}
	}

	struct device_entry *d, *dtmp;
	spa_list_for_each_safe(d, dtmp, &s->devices, link) {
		if (d->id == id) {
			pw_proxy_destroy(d->proxy);
			sync_leds(s);
			return;
		}
	}
}

static const struct pw_registry_events registry_events = {
	PW_VERSION_REGISTRY_EVENTS,
	.global = on_registry_global,
	.global_remove = on_registry_global_remove,
};

static void on_core_error(void *data, uint32_t id, int seq, int res,
			  const char *message)
{
	(void)seq;

	struct state *s = data;
	fprintf(stderr, "msi-mute-leds: pipewire error id=%u res=%d (%s): %s\n",
		id, res, spa_strerror(res), message ? message : "");

	if (id == PW_ID_CORE && res == -EPIPE) {
		s->exit_code = 1;
		pw_main_loop_quit(s->loop);
	}
}

static const struct pw_core_events core_events = {
	PW_VERSION_CORE_EVENTS,
	.error = on_core_error,
};

static void on_signal(void *data, int sig)
{
	(void)sig;
	struct state *s = data;
	pw_main_loop_quit(s->loop);
}

int main(int argc, char *argv[])
{
	bool dry_run = false;
	const char *mute_path = DEFAULT_MUTE_LED;
	const char *mic_path = DEFAULT_MIC_LED;

	int argi = 1;
	if (argi < argc && strcmp(argv[argi], "-n") == 0) {
		dry_run = true;
		argi++;
	}
	if (argc - argi == 2) {
		mute_path = argv[argi];
		mic_path = argv[argi + 1];
	} else if (argc != argi) {
		fprintf(stderr, "usage: %s [-n] [mute_led_path mic_led_path]\n",
			argv[0]);
		return 2;
	}

	/* Skip optional journald logger plugin unless the user explicitly enables it. */
	setenv("PIPEWIRE_LOG_SYSTEMD", "false", 0);
	pw_init(&argc, &argv);

	struct state s = {
		.metadata_id = SPA_ID_INVALID,
		.mute_led = { .path = mute_path, .fd = -1, .last_value = -1, .dry_run = dry_run },
		.mic_led = { .path = mic_path, .fd = -1, .last_value = -1, .dry_run = dry_run },
		.exit_code = 0,
	};
	spa_list_init(&s.nodes);
	spa_list_init(&s.devices);

	s.loop = pw_main_loop_new(NULL);
	if (!s.loop) {
		fprintf(stderr, "msi-mute-leds: failed to create main loop\n");
		s.exit_code = 1;
		goto out;
	}

	struct pw_loop *l = pw_main_loop_get_loop(s.loop);
	pw_loop_add_signal(l, SIGINT, on_signal, &s);
	pw_loop_add_signal(l, SIGTERM, on_signal, &s);

	struct pw_properties *ctx_props = pw_properties_new(
		"support.dbus", "false",
		"module.rt", "false",
		"module.client-node", "false",
		"module.client-device", "false",
		"module.adapter", "false",
		"module.session-manager", "false",
		NULL);
	s.context = pw_context_new(l, ctx_props, 0);
	if (!s.context) {
		fprintf(stderr, "msi-mute-leds: failed to create context\n");
		s.exit_code = 1;
		goto out;
	}

	s.core = pw_context_connect(s.context, NULL, 0);
	if (!s.core) {
		fprintf(stderr, "msi-mute-leds: failed to connect to PipeWire: %s\n",
			strerror(errno));
		s.exit_code = 1;
		goto out;
	}

	pw_core_add_listener(s.core, &s.core_listener, &core_events, &s);

	s.registry = pw_core_get_registry(s.core, PW_VERSION_REGISTRY, 0);
	if (!s.registry) {
		fprintf(stderr, "msi-mute-leds: failed to get registry\n");
		s.exit_code = 1;
		goto out;
	}

	pw_registry_add_listener(s.registry, &s.registry_listener,
				 &registry_events, &s);

	pw_main_loop_run(s.loop);

out:
	while (!spa_list_is_empty(&s.nodes)) {
		struct node_entry *n = spa_list_first(&s.nodes, struct node_entry, link);
		if (n->proxy)
			pw_proxy_destroy(n->proxy);
		else
			node_free(n);
	}
	while (!spa_list_is_empty(&s.devices)) {
		struct device_entry *d = spa_list_first(&s.devices, struct device_entry, link);
		if (d->proxy)
			pw_proxy_destroy(d->proxy);
		else
			device_free(d);
	}
	if (s.metadata_proxy)
		pw_proxy_destroy(s.metadata_proxy);
	if (s.registry) {
		spa_hook_remove(&s.registry_listener);
		pw_proxy_destroy((struct pw_proxy *)s.registry);
	}
	if (s.core) {
		spa_hook_remove(&s.core_listener);
		pw_core_disconnect(s.core);
	}
	if (s.context)
		pw_context_destroy(s.context);
	if (s.loop)
		pw_main_loop_destroy(s.loop);

	free(s.default_sink);
	free(s.default_source);
	led_close(&s.mute_led);
	led_close(&s.mic_led);

	pw_deinit();
	return s.exit_code;
}
