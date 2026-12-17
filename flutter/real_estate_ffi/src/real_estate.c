/*
 * C FFI layer for the real-estate price-range classifier.
 *
 * The Python exporter (real_estate.models.export_ffi) writes a self-contained
 * binary with:
 *   - numeric imputer/scaler statistics
 *   - boolean imputer statistics
 *   - target-encoded categorical maps
 *   - XGBoost multi-class trees
 *   - Persian and English class labels + per-class price statistics
 *
 * This file has no Python or XGBoost dependency. It only needs libc + libm.
 */

#include "real_estate.h"

#include <math.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define RE_FORMAT_VERSION 4u
#define RE_MAGIC "REMODL1"
#define RE_NUMERIC_COUNT 21u
#define RE_BOOL_COUNT 26u
#define RE_CAT_COUNT 9u
#define RE_FEATURE_COUNT (RE_NUMERIC_COUNT + RE_BOOL_COUNT + RE_CAT_COUNT)
#define RE_MAX_CLASSES 64u
#define RE_MAX_CATEGORIES 200000u
#define RE_MAX_TREES 100000u
#define RE_MAX_NODES 1000000u

/* Indices inside the numeric block. Keep in sync with config.NUMERIC_FEATURES. */
#define RE_NUM_LAND_SIZE 0
#define RE_NUM_BUILDING_SIZE 1
#define RE_NUM_ROOMS 2
#define RE_NUM_FLOOR 3
#define RE_NUM_TOTAL_FLOORS 4
#define RE_NUM_UNIT_PER_FLOOR 5
#define RE_NUM_CONSTRUCTION_YEAR 6
#define RE_NUM_BUILDING_AGE 7
#define RE_NUM_LAND_TO_BUILDING 17
#define RE_NUM_FLOOR_RATIO 18
#define RE_NUM_SIZE_PER_ROOM 19
#define RE_NUM_TOTAL_AREA 20

/* Indices inside the boolean block. Keep in sync with config.BOOLEAN_FEATURES. */
#define RE_BOOL_BUSINESS_DEED 0
#define RE_BOOL_BALCONY 1
#define RE_BOOL_ELEVATOR 2
#define RE_BOOL_WAREHOUSE 3
#define RE_BOOL_PARKING 4
#define RE_BOOL_REBUILT 5
#define RE_BOOL_POOL 15
#define RE_BOOL_ALL_CORE 18
#define RE_BOOL_NEW_BUILD 19
#define RE_BOOL_HIGH_FLOOR 20
#define RE_BOOL_GROUND_FLOOR 21
#define RE_BOOL_APARTMENT 22
#define RE_BOOL_VILLA 23
#define RE_BOOL_PLOT 24
#define RE_BOOL_COMMERCIAL 25

/* Indices inside the categorical block. Keep in sync with config.CATEGORICAL_FEATURES. */
#define RE_CAT_CAT2 0
#define RE_CAT_CAT3 1
#define RE_CAT_CITY 2
#define RE_CAT_NEIGHBORHOOD 3
#define RE_CAT_USER_TYPE 4

typedef struct {
    int32_t feature;
    int32_t left;
    int32_t right;
    float threshold;
    float value;
} re_node;

typedef struct {
    char *value;
    double target;
} re_category;

typedef struct {
    uint32_t count;
    double unknown;
    double missing;
    re_category *items;
} re_cat_feature;

typedef struct {
    uint32_t class_id;
    uint32_t n_nodes;
    re_node *nodes;
} re_tree;

struct re_model {
    uint32_t format_version;
    uint32_t n_features;
    uint32_t n_numeric;
    uint32_t n_bool;
    uint32_t n_cat;
    uint32_t n_classes;
    uint32_t n_trees;
    uint32_t n_nodes_total;

    double *num_impute;
    double *num_mean;
    double *num_scale;
    double *bool_impute;
    re_cat_feature *cats;

    double *base_score;
    double *class_median;
    double *class_mean;
    double *class_tip_low;
    double *class_tip_high;
    char **labels_fa;
    char **labels_en;

    re_tree *trees;
};

typedef struct {
    const unsigned char *data;
    size_t size;
    size_t pos;
    int ok;
} re_reader;

typedef struct {
    char *data;
    size_t len;
    size_t cap;
    int failed;
} re_sbuf;

typedef struct {
    const char *alias;
    const char *slug;
} re_alias;

static void re_set_error(char *error, size_t error_size, const char *fmt, ...) {
    va_list ap;
    if (error == NULL || error_size == 0) {
        return;
    }
    va_start(ap, fmt);
    vsnprintf(error, error_size, fmt, ap);
    va_end(ap);
    error[error_size - 1] = '\0';
}

static void re_copy_trimmed(const char *input, char *out, size_t out_size) {
    size_t start = 0;
    size_t end;
    if (out_size == 0) {
        return;
    }
    if (input == NULL) {
        out[0] = '\0';
        return;
    }
    end = strlen(input);
    while (start < end && (input[start] == ' ' || input[start] == '\t' ||
                           input[start] == '\r' || input[start] == '\n')) {
        start++;
    }
    while (end > start && (input[end - 1] == ' ' || input[end - 1] == '\t' ||
                           input[end - 1] == '\r' || input[end - 1] == '\n')) {
        end--;
    }
    if (end - start >= out_size) {
        end = start + out_size - 1;
    }
    memcpy(out, input + start, end - start);
    out[end - start] = '\0';
}

/* ------------------------------------------------------------------------- */
/* Binary reader                                                             */
/* ------------------------------------------------------------------------- */

static int re_take(re_reader *r, const unsigned char **out, size_t n) {
    if (!r->ok || n > r->size - r->pos) {
        r->ok = 0;
        return 0;
    }
    *out = r->data + r->pos;
    r->pos += n;
    return 1;
}

static int re_read_u32(re_reader *r, uint32_t *out) {
    const unsigned char *p;
    if (!re_take(r, &p, 4)) {
        return 0;
    }
    *out = ((uint32_t)p[0]) | ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
    return 1;
}

static int re_read_i32(re_reader *r, int32_t *out) {
    uint32_t value;
    if (!re_read_u32(r, &value)) {
        return 0;
    }
    memcpy(out, &value, sizeof(value));
    return 1;
}

static int re_read_f32(re_reader *r, float *out) {
    uint32_t value;
    if (!re_read_u32(r, &value)) {
        return 0;
    }
    memcpy(out, &value, sizeof(value));
    return 1;
}

static int re_read_f64(re_reader *r, double *out) {
    const unsigned char *p;
    uint64_t value;
    if (!re_take(r, &p, 8)) {
        return 0;
    }
    value = ((uint64_t)p[0]) | ((uint64_t)p[1] << 8) |
            ((uint64_t)p[2] << 16) | ((uint64_t)p[3] << 24) |
            ((uint64_t)p[4] << 32) | ((uint64_t)p[5] << 40) |
            ((uint64_t)p[6] << 48) | ((uint64_t)p[7] << 56);
    memcpy(out, &value, sizeof(value));
    return 1;
}

static char *re_read_string(re_reader *r, char *error, size_t error_size) {
    uint32_t length;
    const unsigned char *p;
    char *text;

    if (!re_read_u32(r, &length)) {
        re_set_error(error, error_size, "Truncated model file (string length).");
        return NULL;
    }
    if (!re_take(r, &p, length)) {
        re_set_error(error, error_size, "Truncated model file (string body).");
        return NULL;
    }
    text = (char *)malloc((size_t)length + 1);
    if (text == NULL) {
        re_set_error(error, error_size, "Out of memory while reading model strings.");
        return NULL;
    }
    if (length > 0) {
        memcpy(text, p, length);
    }
    text[length] = '\0';
    return text;
}

/* ------------------------------------------------------------------------- */
/* Model lifetime                                                            */
/* ------------------------------------------------------------------------- */

void re_model_free(re_model *model) {
    uint32_t i;
    if (model == NULL) {
        return;
    }

    free(model->num_impute);
    free(model->num_mean);
    free(model->num_scale);
    free(model->bool_impute);

    if (model->cats != NULL) {
        for (i = 0; i < model->n_cat; i++) {
            uint32_t j;
            if (model->cats[i].items == NULL) {
                continue;
            }
            for (j = 0; j < model->cats[i].count; j++) {
                free(model->cats[i].items[j].value);
            }
            free(model->cats[i].items);
        }
        free(model->cats);
    }

    free(model->base_score);
    free(model->class_median);
    free(model->class_mean);
    free(model->class_tip_low);
    free(model->class_tip_high);

    if (model->labels_fa != NULL) {
        for (i = 0; i < model->n_classes; i++) {
            free(model->labels_fa[i]);
        }
        free(model->labels_fa);
    }
    if (model->labels_en != NULL) {
        for (i = 0; i < model->n_classes; i++) {
            free(model->labels_en[i]);
        }
        free(model->labels_en);
    }

    if (model->trees != NULL) {
        for (i = 0; i < model->n_trees; i++) {
            free(model->trees[i].nodes);
        }
        free(model->trees);
    }

    free(model);
}

static re_model *re_model_parse(const unsigned char *data,
                                size_t size,
                                char *error,
                                size_t error_size) {
    re_reader reader;
    re_model *model;
    uint32_t version;
    uint32_t n_features;
    uint32_t n_numeric;
    uint32_t n_bool;
    uint32_t n_cat;
    uint32_t n_classes;
    uint32_t n_trees;
    uint32_t n_nodes_total;
    uint32_t reserved;
    uint32_t i;
    uint32_t total_nodes = 0;

    if (data == NULL || size < 8 || memcmp(data, RE_MAGIC, 8) != 0) {
        re_set_error(error, error_size, "Invalid model file (bad magic).");
        return NULL;
    }

    reader.data = data;
    reader.size = size;
    reader.pos = 8;
    reader.ok = 1;

    if (!re_read_u32(&reader, &version) ||
        !re_read_u32(&reader, &n_features) ||
        !re_read_u32(&reader, &n_numeric) ||
        !re_read_u32(&reader, &n_bool) ||
        !re_read_u32(&reader, &n_cat) ||
        !re_read_u32(&reader, &n_classes) ||
        !re_read_u32(&reader, &n_trees) ||
        !re_read_u32(&reader, &n_nodes_total) ||
        !re_read_u32(&reader, &reserved)) {
        re_set_error(error, error_size, "Truncated model header.");
        return NULL;
    }

    if (version != RE_FORMAT_VERSION) {
        re_set_error(error, error_size,
                     "Unsupported model format v%u (this build needs v%u). "
                     "Re-run `python -m real_estate.models.export_ffi`.",
                     (unsigned)version, (unsigned)RE_FORMAT_VERSION);
        return NULL;
    }
    if (n_features != RE_FEATURE_COUNT || n_numeric != RE_NUMERIC_COUNT ||
        n_bool != RE_BOOL_COUNT || n_cat != RE_CAT_COUNT) {
        re_set_error(error, error_size,
                     "Unsupported feature layout (%u/%u/%u/%u).",
                     (unsigned)n_features, (unsigned)n_numeric,
                     (unsigned)n_bool, (unsigned)n_cat);
        return NULL;
    }
    if (n_classes == 0 || n_classes > RE_MAX_CLASSES) {
        re_set_error(error, error_size, "Invalid class count: %u.",
                     (unsigned)n_classes);
        return NULL;
    }
    if (n_trees == 0 || n_trees > RE_MAX_TREES) {
        re_set_error(error, error_size, "Invalid tree count: %u.",
                     (unsigned)n_trees);
        return NULL;
    }

    model = (re_model *)calloc(1, sizeof(*model));
    if (model == NULL) {
        re_set_error(error, error_size, "Out of memory while allocating model.");
        return NULL;
    }

    model->format_version = version;
    model->n_features = n_features;
    model->n_numeric = n_numeric;
    model->n_bool = n_bool;
    model->n_cat = n_cat;
    model->n_classes = n_classes;
    model->n_trees = n_trees;
    model->n_nodes_total = n_nodes_total;

    model->num_impute = (double *)calloc(n_numeric, sizeof(double));
    model->num_mean = (double *)calloc(n_numeric, sizeof(double));
    model->num_scale = (double *)calloc(n_numeric, sizeof(double));
    model->bool_impute = (double *)calloc(n_bool, sizeof(double));
    model->base_score = (double *)calloc(n_classes, sizeof(double));
    model->class_median = (double *)calloc(n_classes, sizeof(double));
    model->class_mean = (double *)calloc(n_classes, sizeof(double));
    model->class_tip_low = (double *)calloc(n_classes, sizeof(double));
    model->class_tip_high = (double *)calloc(n_classes, sizeof(double));
    model->labels_fa = (char **)calloc(n_classes, sizeof(char *));
    model->labels_en = (char **)calloc(n_classes, sizeof(char *));
    model->cats = (re_cat_feature *)calloc(n_cat, sizeof(re_cat_feature));
    model->trees = (re_tree *)calloc(n_trees, sizeof(re_tree));

    if (model->num_impute == NULL || model->num_mean == NULL ||
        model->num_scale == NULL || model->bool_impute == NULL ||
        model->base_score == NULL || model->class_median == NULL ||
        model->class_mean == NULL || model->class_tip_low == NULL ||
        model->class_tip_high == NULL || model->labels_fa == NULL ||
        model->labels_en == NULL || model->cats == NULL ||
        model->trees == NULL) {
        re_set_error(error, error_size, "Out of memory while allocating model arrays.");
        re_model_free(model);
        return NULL;
    }

    for (i = 0; i < n_numeric; i++) {
        if (!re_read_f64(&reader, &model->num_impute[i])) {
            goto truncated;
        }
    }
    for (i = 0; i < n_numeric; i++) {
        if (!re_read_f64(&reader, &model->num_mean[i])) {
            goto truncated;
        }
    }
    for (i = 0; i < n_numeric; i++) {
        if (!re_read_f64(&reader, &model->num_scale[i])) {
            goto truncated;
        }
    }
    for (i = 0; i < n_bool; i++) {
        if (!re_read_f64(&reader, &model->bool_impute[i])) {
            goto truncated;
        }
    }

    for (i = 0; i < n_cat; i++) {
        uint32_t count;
        uint32_t j;
        if (!re_read_u32(&reader, &count) ||
            !re_read_f64(&reader, &model->cats[i].unknown) ||
            !re_read_f64(&reader, &model->cats[i].missing)) {
            goto truncated;
        }
        if (count > RE_MAX_CATEGORIES) {
            re_set_error(error, error_size, "Too many categories in feature %u.", (unsigned)i);
            re_model_free(model);
            return NULL;
        }
        model->cats[i].count = count;
        if (count > 0) {
            model->cats[i].items = (re_category *)calloc(count, sizeof(re_category));
            if (model->cats[i].items == NULL) {
                re_set_error(error, error_size, "Out of memory for categories.");
                re_model_free(model);
                return NULL;
            }
        }
        for (j = 0; j < count; j++) {
            char *text = re_read_string(&reader, error, error_size);
            if (text == NULL) {
                re_model_free(model);
                return NULL;
            }
            model->cats[i].items[j].value = text;
            if (!re_read_f64(&reader, &model->cats[i].items[j].target)) {
                goto truncated;
            }
        }
    }

    for (i = 0; i < n_classes; i++) {
        if (!re_read_f64(&reader, &model->base_score[i])) {
            goto truncated;
        }
    }

    for (i = 0; i < n_classes; i++) {
        if (!re_read_f64(&reader, &model->class_median[i]) ||
            !re_read_f64(&reader, &model->class_mean[i]) ||
            !re_read_f64(&reader, &model->class_tip_low[i]) ||
            !re_read_f64(&reader, &model->class_tip_high[i])) {
            goto truncated;
        }
        model->labels_fa[i] = re_read_string(&reader, error, error_size);
        if (model->labels_fa[i] == NULL) {
            re_model_free(model);
            return NULL;
        }
        model->labels_en[i] = re_read_string(&reader, error, error_size);
        if (model->labels_en[i] == NULL) {
            re_model_free(model);
            return NULL;
        }
    }

    for (i = 0; i < n_trees; i++) {
        uint32_t class_id;
        uint32_t node_count;
        uint32_t j;
        if (!re_read_u32(&reader, &class_id) ||
            !re_read_u32(&reader, &node_count)) {
            goto truncated;
        }
        if (class_id >= n_classes) {
            re_set_error(error, error_size, "Tree %u has invalid class id %u.",
                         (unsigned)i, (unsigned)class_id);
            re_model_free(model);
            return NULL;
        }
        if (node_count == 0 || node_count > RE_MAX_NODES) {
            re_set_error(error, error_size, "Tree %u has invalid node count %u.",
                         (unsigned)i, (unsigned)node_count);
            re_model_free(model);
            return NULL;
        }
        model->trees[i].class_id = class_id;
        model->trees[i].n_nodes = node_count;
        model->trees[i].nodes = (re_node *)calloc(node_count, sizeof(re_node));
        if (model->trees[i].nodes == NULL) {
            re_set_error(error, error_size, "Out of memory for tree nodes.");
            re_model_free(model);
            return NULL;
        }
        for (j = 0; j < node_count; j++) {
            re_node *node = &model->trees[i].nodes[j];
            if (!re_read_i32(&reader, &node->feature) ||
                !re_read_i32(&reader, &node->left) ||
                !re_read_i32(&reader, &node->right) ||
                !re_read_f32(&reader, &node->threshold) ||
                !re_read_f32(&reader, &node->value)) {
                goto truncated;
            }
            if (node->feature < -1 || node->feature >= (int32_t)n_features) {
                re_set_error(error, error_size,
                             "Tree %u has invalid feature index %d.",
                             (unsigned)i, (int)node->feature);
                re_model_free(model);
                return NULL;
            }
            if (node->left < -1 || node->left >= (int32_t)node_count ||
                node->right < -1 || node->right >= (int32_t)node_count) {
                re_set_error(error, error_size,
                             "Tree %u has an invalid child index.", (unsigned)i);
                re_model_free(model);
                return NULL;
            }
        }
        total_nodes += node_count;
    }

    if (!reader.ok) {
        goto truncated;
    }
    if (reader.pos != reader.size) {
        re_set_error(error, error_size, "Unexpected trailing bytes in model file.");
        re_model_free(model);
        return NULL;
    }
    if (n_nodes_total != 0 && total_nodes != n_nodes_total) {
        re_set_error(error, error_size,
                     "Model node count mismatch (%u != %u).",
                     (unsigned)total_nodes, (unsigned)n_nodes_total);
        re_model_free(model);
        return NULL;
    }

    return model;

truncated:
    re_set_error(error, error_size, "Truncated model file.");
    re_model_free(model);
    return NULL;
}

re_model *re_model_load_from_memory(const void *data,
                                    size_t size,
                                    char *error,
                                    size_t error_size) {
    if (error != NULL && error_size > 0) {
        error[0] = '\0';
    }
    return re_model_parse((const unsigned char *)data, size, error, error_size);
}

re_model *re_model_load(const char *path, char *error, size_t error_size) {
    FILE *file;
    long length;
    unsigned char *data;
    size_t read_count;
    re_model *model;

    if (error != NULL && error_size > 0) {
        error[0] = '\0';
    }
    if (path == NULL || *path == '\0') {
        re_set_error(error, error_size, "Model path is empty.");
        return NULL;
    }

    file = fopen(path, "rb");
    if (file == NULL) {
        re_set_error(error, error_size, "Cannot open model file: %s", path);
        return NULL;
    }
    if (fseek(file, 0, SEEK_END) != 0) {
        fclose(file);
        re_set_error(error, error_size, "Cannot seek model file: %s", path);
        return NULL;
    }
    length = ftell(file);
    if (length < 0) {
        fclose(file);
        re_set_error(error, error_size, "Cannot read model file size: %s", path);
        return NULL;
    }
    if (fseek(file, 0, SEEK_SET) != 0) {
        fclose(file);
        re_set_error(error, error_size, "Cannot rewind model file: %s", path);
        return NULL;
    }

    data = (unsigned char *)malloc((size_t)length);
    if (data == NULL) {
        fclose(file);
        re_set_error(error, error_size, "Out of memory reading model file.");
        return NULL;
    }
    read_count = fread(data, 1, (size_t)length, file);
    fclose(file);
    if (read_count != (size_t)length) {
        free(data);
        re_set_error(error, error_size, "Short read from model file: %s", path);
        return NULL;
    }

    model = re_model_parse(data, (size_t)length, error, error_size);
    free(data);
    return model;
}

/* ------------------------------------------------------------------------- */
/* Strings, slugs and aliases                                                */
/* ------------------------------------------------------------------------- */

static const re_alias RE_CITY_ALIASES[] = {
    {"تهران", "tehran"},
    {"کرج", "karaj"},
    {"مشهد", "mashhad"},
    {"اصفهان", "isfahan"},
    {"شیراز", "shiraz"},
    {"تبریز", "tabriz"},
    {"اهواز", "ahvaz"},
    {"قم", "qom"},
    {"رشت", "rasht"},
    {"کیش", "kish"},
    {"کرمان", "kerman"},
    {"یزد", "yazd"},
    {"اردبیل", "ardabil"},
    {"همدان", "hamedan"},
    {"کرمانشاه", "kermanshah"},
    {"ارومیه", "urmia"},
    {"زاهدان", "zahedan"},
    {"بندرعباس", "bandar-abbas"},
    {"بندر عباس", "bandar-abbas"},
    {"ساری", "sari"},
    {"گرگان", "gorgan"},
    {"قزوین", "qazvin"},
    {"خرم آباد", "khorramabad"},
    {"خرم‌آباد", "khorramabad"},
    {"سنندج", "sanandaj"},
    {"اراک", "arak"},
    {"بوشهر", "bushehr"},
    {"بیرجند", "birjand"},
    {"نوشهر", "nowshahr"},
    {"چالوس", "chalous"},
    {"رامسر", "ramsar"},
    {"فولادشهر", "foolad-shahr"},
    {"فولاد شهر", "foolad-shahr"},
    {"پرند", "parand-city"},
    {"پردیس", "pardis-city"},
    {"اندیشه", "andisheh-new-town"},
    {"شهریار", "shahriar-city"},
    {"اسلامشهر", "eslamshahr"},
    {"اسلام شهر", "eslamshahr"},
    {"ورامین", "varamin"},
    {"پاکدشت", "pakdasht-city"},
    {"رباط کریم", "robat-karim"},
    {"رباط‌کریم", "robat-karim"},
    {"مرند", "marand"},
    {"مراغه", "maragheh"},
    {"نجف آباد", "najafabad"},
    {"نجف‌آباد", "najafabad"},
    {"خمینی شهر", "khomeyni-shahr"},
    {"خمینی‌شهر", "khomeyni-shahr"},
    {"شاهین شهر", "shahin-shahr"},
    {"شاهین‌شهر", "shahin-shahr"},
    {"قدس", "qods"},
    {"ملارد", "malard"},
    {"نسیم شهر", "nasimshahr"},
    {"نسیم‌شهر", "nasimshahr"},
    {"گلستان", "golestan"},
    {"بهارستان", "baharestan"},
    {"شهرکرد", "shahrekord"},
    {"بجنورد", "bojnurd"},
    {"خوی", "khoy"},
    {"زنجان", "zanjan"},
    {"قائم شهر", "qaem-shahr"},
    {"قائم‌شهر", "qaem-shahr"},
    {"لاهیجان", "lahijan"},
    {"آمل", "amol"},
    {"بابل", "babol"},
    {"بابلسر", "babolsar"},
    {"تنکابن", "tonekabon"},
    {"انزلی", "bandar-anzali"},
    {"بندر انزلی", "bandar-anzali"},
    {"آبادان", "abadan"},
    {"دزفول", "dezful"},
    {"اندیمشک", "andimeshk"},
    {"ایلام", "ilam"},
    {"یاسوج", "yasuj"},
    {"بندر لنگه", "bandar-lengeh"},
    {"میناب", "minab"},
    {"جهرم", "jahrom"},
    {"فسا", "fasa"},
    {"مرودشت", "marvdasht"},
    {"کازرون", "kazerun"},
    {"بروجرد", "borujerd"},
    {"دورود", "dorud"},
    {"ملایر", "malayer"},
    {"ساوه", "saveh"},
    {"بندر امام خمینی", "bandar-Imam-khomeini"},
    {"parand", "parand-city"},
    {"pardis", "pardis-city"},
    {"andisheh", "andisheh-new-town"},
    {"shahriar", "shahriar-city"},
    {"pakdasht", "pakdasht-city"},
    {"bandar imam khomeini", "bandar-Imam-khomeini"},
};

static const re_alias RE_PROPERTY_ALIASES[] = {
    {"apartment", "apartment-sell"},
    {"flat", "apartment-sell"},
    {"آپارتمان", "apartment-sell"},
    {"villa", "house-villa-sell"},
    {"ویلا", "house-villa-sell"},
    {"house", "house-villa-sell"},
    {"خانه", "house-villa-sell"},
    {"plot", "plot-old"},
    {"land", "plot-old"},
    {"زمین", "plot-old"},
    {"shop", "shop-sell"},
    {"store", "shop-sell"},
    {"مغازه", "shop-sell"},
    {"فروشگاه", "shop-sell"},
    {"office", "office-sell"},
    {"دفتر", "office-sell"},
    {"اداری", "office-sell"},
    {"industrial", "industry-agriculture-business-sell"},
    {"industry", "industry-agriculture-business-sell"},
    {"کارگاه", "industry-agriculture-business-sell"},
    {"کارخانه", "industry-agriculture-business-sell"},
    {"presell", "presell"},
    {"presale", "presell"},
    {"پیش فروش", "presell"},
    {"پیش‌فروش", "presell"},
    {"partnership", "partnership"},
    {"مشارکت", "partnership"},
    {"apartment-sell", "apartment-sell"},
    {"house-villa-sell", "house-villa-sell"},
    {"plot-old", "plot-old"},
    {"shop-sell", "shop-sell"},
    {"office-sell", "office-sell"},
    {"industry-agriculture-business-sell", "industry-agriculture-business-sell"},
};

static const re_alias RE_NEIGHBORHOOD_ALIASES[] = {
    {"زعفرانیه", "zafaraniyeh"},
    {"الهیه", "elahiyeh"},
    {"نیاوران", "niavaran"},
    {"پاسداران", "pasdaran"},
    {"سعادت آباد", "saadat-abad"},
    {"سعادت‌آباد", "saadat-abad"},
    {"ولنجک", "velenjak"},
    {"جردن", "jordan"},
    {"ونک", "vanak"},
    {"میرداماد", "mirdamad"},
    {"قیطریه", "qeytariyeh"},
    {"فرمانیه", "farmaniyeh"},
    {"شهرک غرب", "shahrak-e-gharb"},
    {"پونک", "poonak"},
    {"نارمک", "narmak"},
    {"گیشا", "gisha"},
    {"یوسف آباد", "yousef-abad"},
    {"یوسف‌آباد", "yousef-abad"},
    {"امیرآباد", "amir-abad"},
    {"مرزداران", "marzdaran"},
    {"دروس", "darrous"},
    {"شهرزیبا", "shahr-e-ziba"},
    {"افسریه", "afsariyeh"},
    {"نازی آباد", "nazi-abad"},
    {"نازی‌آباد", "nazi-abad"},
    {"عباس آباد", "abbas-abad"},
    {"عباس‌آباد", "abbas-abad"},
    {"تجریش", "tajrish"},
    {"اکباتان", "ekbatan"},
    {"شادمان", "shadman"},
    {"گیشا", "gisha"},
    {"چیتگر", "chitgar"},
    {"چیتگر دریاچه", "chitgar-lake"},
    {"تهرانپارس", "tehransar"},
    {"تهران پارس", "tehransar"},
    {"پیروزی", "pirouzi"},
    {"سیدخندان", "seyed-khandan"},
    {"سید خندان", "seyed-khandan"},
    {"ستارخان", "sattarkhan"},
    {"صادقیه", "sadeghiyeh"},
    {"بریانک", "beryanak"},
    {"اختیاریه", "ekhtiyariyeh"},
    {"شهرک ولیعصر", "shahrak-e-vali-e-asr"},
    {"شهرک ولی عصر", "shahrak-e-vali-e-asr"},
    {"مسعودیه", "masoudieh"},
    {"نیلوفر", "niloufar"},
    {"فلاح", "fallah"},
    {"هفت حوض", "haft-hoz"},
    {"هفت‌حوض", "haft-hoz"},
    {"جی", "jey"},
    {"جیحون", "jeyhoun"},
    {"سرسبیل", "sarsabil"},
    {"هراوی", "heravi"},
    {"کوهک", "kuhak"},
    {"حکیمیه", "hakimiyeh"},
    {"امانیه", "amaniyeh"},
    {"خلیج فارس", "khalij-e-fars"},
    {"دولت آباد", "dolat-abad"},
    {"دولت‌آباد", "dolat-abad"},
    {"غفاری", "oghaf"},
    {"قلحک", "gholhak"},
    {"قلهک", "gholhak"},
    {"امیر آباد", "amir-abad"},
    {"امیر‌آباد", "amir-abad"},
    {"نظام آباد", "nezam-abad"},
    {"نظام‌آباد", "nezam-abad"},
    {"اوژن", "ozgol"},
    {"ازگل", "ozgol"},
    {"طرشت", "tarasht"},
    {"جوادیه", "javadiyeh"},
    {"مجیدیه", "majidiyeh"},
};

static void re_normalize_key(const char *input, char *out, size_t out_size) {
    size_t i = 0;
    size_t j = 0;
    if (out_size == 0) {
        return;
    }
    if (input == NULL) {
        out[0] = '\0';
        return;
    }
    while (input[i] != '\0' && j + 1 < out_size) {
        unsigned char c = (unsigned char)input[i];
        /* ZWNJ (U+200C) */
        if (c == 0xE2 && (unsigned char)input[i + 1] == 0x80 &&
            (unsigned char)input[i + 2] == 0x8C) {
            i += 3;
            continue;
        }
        /* Arabic Yeh (U+064A) -> Persian Yeh (U+06CC) */
        if (c == 0xD9 && (unsigned char)input[i + 1] == 0x8A) {
            if (j + 2 < out_size) {
                out[j++] = (char)0xDB;
                out[j++] = (char)0x8C;
            }
            i += 2;
            continue;
        }
        /* Arabic Kaf (U+0643) -> Persian Kaf (U+06A9) */
        if (c == 0xD9 && (unsigned char)input[i + 1] == 0x83) {
            if (j + 2 < out_size) {
                out[j++] = (char)0xDA;
                out[j++] = (char)0xA9;
            }
            i += 2;
            continue;
        }
        if (c == ' ' || c == '\t' || c == '\r' || c == '\n' ||
            c == '-' || c == '_') {
            i++;
            continue;
        }
        if (c >= 'A' && c <= 'Z') {
            out[j++] = (char)(c - 'A' + 'a');
        } else {
            out[j++] = (char)c;
        }
        i++;
    }
    out[j] = '\0';
}

static int re_is_ascii(const char *text) {
    const unsigned char *p = (const unsigned char *)text;
    if (text == NULL) {
        return 0;
    }
    while (*p != '\0') {
        if (*p >= 0x80) {
            return 0;
        }
        p++;
    }
    return 1;
}

static void re_slugify(const char *input, char *out, size_t out_size) {
    size_t i = 0;
    size_t j = 0;
    int last_dash = 0;
    if (out_size == 0) {
        return;
    }
    if (input == NULL) {
        out[0] = '\0';
        return;
    }
    while (input[i] != '\0' && j + 1 < out_size) {
        unsigned char c = (unsigned char)input[i];
        if (c == ' ' || c == '\t' || c == '\r' || c == '\n' ||
            c == '_' || c == '-') {
            if (j > 0 && !last_dash) {
                out[j++] = '-';
                last_dash = 1;
            }
            i++;
            continue;
        }
        if (c >= 'A' && c <= 'Z') {
            out[j++] = (char)(c - 'A' + 'a');
        } else {
            out[j++] = (char)c;
        }
        last_dash = 0;
        i++;
    }
    while (j > 0 && out[j - 1] == '-') {
        j--;
    }
    out[j] = '\0';
}

static const char *re_lookup_alias(const re_alias *table,
                                   size_t table_size,
                                   const char *input) {
    char key[512];
    size_t i;
    if (input == NULL || *input == '\0') {
        return NULL;
    }
    re_normalize_key(input, key, sizeof(key));
    for (i = 0; i < table_size; i++) {
        char alias_key[512];
        re_normalize_key(table[i].alias, alias_key, sizeof(alias_key));
        if (strcmp(key, alias_key) == 0) {
            return table[i].slug;
        }
    }
    return NULL;
}

static const char *re_find_category_ci(const re_cat_feature *feature,
                                       const char *value) {
    char key[512];
    uint32_t i;
    if (feature == NULL || value == NULL || *value == '\0') {
        return NULL;
    }
    re_normalize_key(value, key, sizeof(key));
    for (i = 0; i < feature->count; i++) {
        char category_key[512];
        if (feature->items[i].value == NULL) {
            continue;
        }
        re_normalize_key(feature->items[i].value, category_key, sizeof(category_key));
        if (strcmp(key, category_key) == 0) {
            return feature->items[i].value;
        }
    }
    return NULL;
}

static void re_resolve_place(const re_model *model,
                             const re_alias *table,
                             size_t table_size,
                             const char *input,
                             uint32_t feature_index,
                             const char *fallback,
                             char *out,
                             size_t out_size) {
    const char *alias;
    const char *actual;

    if (input == NULL || *input == '\0') {
        re_copy_trimmed(fallback, out, out_size);
        return;
    }

    alias = re_lookup_alias(table, table_size, input);
    if (alias != NULL) {
        re_copy_trimmed(alias, out, out_size);
    } else if (re_is_ascii(input)) {
        re_slugify(input, out, out_size);
    } else {
        re_copy_trimmed(input, out, out_size);
    }

    if (model != NULL && feature_index < model->n_cat) {
        actual = re_find_category_ci(&model->cats[feature_index], out);
        if (actual != NULL) {
            re_copy_trimmed(actual, out, out_size);
        }
    }
}

/* ------------------------------------------------------------------------- */
/* Prediction                                                                */
/* ------------------------------------------------------------------------- */

static double re_category_value(const re_cat_feature *feature, const char *value) {
    uint32_t i;
    if (feature == NULL) {
        return 0.0;
    }
    if (value == NULL || *value == '\0') {
        for (i = 0; i < feature->count; i++) {
            if (feature->items[i].value != NULL &&
                strcmp(feature->items[i].value, "missing") == 0) {
                return feature->items[i].target;
            }
        }
        return feature->missing;
    }
    for (i = 0; i < feature->count; i++) {
        if (feature->items[i].value != NULL &&
            strcmp(feature->items[i].value, value) == 0) {
            return feature->items[i].target;
        }
    }
    return feature->unknown;
}

static double re_tristate(int value) {
    if (value == 1) {
        return 1.0;
    }
    if (value == 0) {
        return 0.0;
    }
    return NAN;
}

static void re_build_features(const re_model *model,
                              double building_size,
                              double land_size,
                              int rooms,
                              int construction_year,
                              int floor,
                              int total_floors,
                              int unit_per_floor,
                              int elevator,
                              int parking,
                              int warehouse,
                              int balcony,
                              int rebuilt,
                              int pool,
                              int business_deed,
                              const char *city,
                              const char *neighborhood,
                              const char *property,
                              float *out) {
    double numeric[RE_NUMERIC_COUNT];
    double booleans[RE_BOOL_COUNT];
    const char *categories[RE_CAT_COUNT];
    uint32_t i;

    for (i = 0; i < RE_NUMERIC_COUNT; i++) {
        numeric[i] = NAN;
    }
    numeric[RE_NUM_BUILDING_SIZE] = building_size;
    if (isfinite(land_size) && land_size > 0.0) {
        numeric[RE_NUM_LAND_SIZE] = land_size;
    }
    if (rooms >= 0) {
        numeric[RE_NUM_ROOMS] = (double)rooms;
    }
    if (floor != INT32_MIN) {
        numeric[RE_NUM_FLOOR] = (double)floor;
    }
    if (total_floors > 0) {
        numeric[RE_NUM_TOTAL_FLOORS] = (double)total_floors;
    }
    if (unit_per_floor > 0) {
        numeric[RE_NUM_UNIT_PER_FLOOR] = (double)unit_per_floor;
    }
    if (construction_year > 0) {
        numeric[RE_NUM_CONSTRUCTION_YEAR] = (double)construction_year;
    }
    /* building_age stays NaN, exactly like classify.py's single listing. */

    /* Derived ratios, mirroring data.load._add_derived_features. */
    if (!isnan(numeric[RE_NUM_LAND_SIZE])) {
        double ratio = numeric[RE_NUM_LAND_SIZE] / building_size;
        if (ratio < 0.0) {
            ratio = 0.0;
        }
        if (ratio > 20.0) {
            ratio = 20.0;
        }
        numeric[RE_NUM_LAND_TO_BUILDING] = ratio;
        numeric[RE_NUM_TOTAL_AREA] =
            building_size + numeric[RE_NUM_LAND_SIZE];
    } else {
        numeric[RE_NUM_TOTAL_AREA] = building_size;
    }
    if (!isnan(numeric[RE_NUM_FLOOR]) && !isnan(numeric[RE_NUM_TOTAL_FLOORS])) {
        double ratio = numeric[RE_NUM_FLOOR] / numeric[RE_NUM_TOTAL_FLOORS];
        if (ratio < -1.0) {
            ratio = -1.0;
        }
        if (ratio > 2.0) {
            ratio = 2.0;
        }
        numeric[RE_NUM_FLOOR_RATIO] = ratio;
    }
    if (!isnan(numeric[RE_NUM_ROOMS])) {
        double divisor = numeric[RE_NUM_ROOMS] < 1.0 ? 1.0 : numeric[RE_NUM_ROOMS];
        numeric[RE_NUM_SIZE_PER_ROOM] = building_size / divisor;
    }

    for (i = 0; i < RE_NUMERIC_COUNT; i++) {
        double value = numeric[i];
        double scale;
        if (isnan(value)) {
            value = model->num_impute[i];
        }
        scale = model->num_scale[i];
        if (scale == 0.0 || isnan(scale)) {
            scale = 1.0;
        }
        out[i] = (float)((value - model->num_mean[i]) / scale);
    }

    for (i = 0; i < RE_BOOL_COUNT; i++) {
        booleans[i] = NAN;
    }
    booleans[RE_BOOL_ELEVATOR] = re_tristate(elevator);
    booleans[RE_BOOL_WAREHOUSE] = re_tristate(warehouse);
    booleans[RE_BOOL_PARKING] = re_tristate(parking);
    booleans[RE_BOOL_BALCONY] = re_tristate(balcony);
    booleans[RE_BOOL_REBUILT] = re_tristate(rebuilt);
    booleans[RE_BOOL_POOL] = re_tristate(pool);
    booleans[RE_BOOL_BUSINESS_DEED] = re_tristate(business_deed);

    if (!isnan(booleans[RE_BOOL_ELEVATOR]) &&
        !isnan(booleans[RE_BOOL_PARKING]) &&
        !isnan(booleans[RE_BOOL_WAREHOUSE])) {
        booleans[RE_BOOL_ALL_CORE] =
            (booleans[RE_BOOL_ELEVATOR] == 1.0 &&
             booleans[RE_BOOL_PARKING] == 1.0 &&
             booleans[RE_BOOL_WAREHOUSE] == 1.0)
                ? 1.0
                : 0.0;
    }
    if (!isnan(numeric[RE_NUM_FLOOR])) {
        booleans[RE_BOOL_HIGH_FLOOR] =
            numeric[RE_NUM_FLOOR] >= 10.0 ? 1.0 : 0.0;
        booleans[RE_BOOL_GROUND_FLOOR] =
            numeric[RE_NUM_FLOOR] == 0.0 ? 1.0 : 0.0;
    }

    if (property != NULL) {
        if (strcmp(property, "apartment-sell") == 0) {
            booleans[RE_BOOL_APARTMENT] = 1.0;
            booleans[RE_BOOL_VILLA] = 0.0;
            booleans[RE_BOOL_PLOT] = 0.0;
            booleans[RE_BOOL_COMMERCIAL] = 0.0;
        } else if (strcmp(property, "house-villa-sell") == 0) {
            booleans[RE_BOOL_APARTMENT] = 0.0;
            booleans[RE_BOOL_VILLA] = 1.0;
            booleans[RE_BOOL_PLOT] = 0.0;
            booleans[RE_BOOL_COMMERCIAL] = 0.0;
        } else if (strcmp(property, "plot-old") == 0) {
            booleans[RE_BOOL_APARTMENT] = 0.0;
            booleans[RE_BOOL_VILLA] = 0.0;
            booleans[RE_BOOL_PLOT] = 1.0;
            booleans[RE_BOOL_COMMERCIAL] = 0.0;
        } else {
            booleans[RE_BOOL_APARTMENT] = 0.0;
            booleans[RE_BOOL_VILLA] = 0.0;
            booleans[RE_BOOL_PLOT] = 0.0;
            booleans[RE_BOOL_COMMERCIAL] =
                (strcmp(property, "shop-sell") == 0 ||
                 strcmp(property, "office-sell") == 0 ||
                 strcmp(property, "industry-agriculture-business-sell") == 0 ||
                 strcmp(property, "partnership") == 0)
                    ? 1.0
                    : 0.0;
        }
    }

    for (i = 0; i < RE_BOOL_COUNT; i++) {
        double value = booleans[i];
        if (isnan(value)) {
            value = model->bool_impute[i];
        }
        out[RE_NUMERIC_COUNT + i] = (float)value;
    }

    for (i = 0; i < RE_CAT_COUNT; i++) {
        categories[i] = NULL;
    }
    /* cat2 is a model feature; mirror data/classify.py's cat3 -> cat2 map. */
    categories[RE_CAT_CAT2] = "residential-sell";
    if (property != NULL) {
        if (strcmp(property, "shop-sell") == 0 ||
            strcmp(property, "office-sell") == 0 ||
            strcmp(property, "industry-agriculture-business-sell") == 0) {
            categories[RE_CAT_CAT2] = "commercial-sell";
        } else if (strcmp(property, "presell") == 0 ||
                   strcmp(property, "partnership") == 0) {
            categories[RE_CAT_CAT2] = "real-estate-services";
        }
    }
    categories[RE_CAT_CAT3] = property;
    categories[RE_CAT_CITY] = city;
    categories[RE_CAT_NEIGHBORHOOD] = neighborhood;
    categories[RE_CAT_USER_TYPE] = "شخصی";

    for (i = 0; i < RE_CAT_COUNT; i++) {
        out[RE_NUMERIC_COUNT + RE_BOOL_COUNT + i] =
            (float)re_category_value(&model->cats[i], categories[i]);
    }
}

static int re_predict_probabilities(const re_model *model,
                                    const float *features,
                                    double *probabilities) {
    double margins[RE_MAX_CLASSES];
    uint32_t i;
    double max_margin;
    double total = 0.0;

    for (i = 0; i < model->n_classes; i++) {
        margins[i] = model->base_score[i];
    }

    for (i = 0; i < model->n_trees; i++) {
        const re_tree *tree = &model->trees[i];
        int32_t node_index = 0;
        const re_node *node;

        while (node_index >= 0 && (uint32_t)node_index < tree->n_nodes) {
            node = &tree->nodes[node_index];
            if (node->left < 0 || node->right < 0) {
                break;
            }
            if (features[node->feature] < node->threshold) {
                node_index = node->left;
            } else {
                node_index = node->right;
            }
        }

        if (node_index < 0 || (uint32_t)node_index >= tree->n_nodes) {
            return -1;
        }
        node = &tree->nodes[node_index];
        margins[tree->class_id] += (double)node->value;
    }

    max_margin = margins[0];
    for (i = 1; i < model->n_classes; i++) {
        if (margins[i] > max_margin) {
            max_margin = margins[i];
        }
    }
    for (i = 0; i < model->n_classes; i++) {
        double value = exp(margins[i] - max_margin);
        probabilities[i] = value;
        total += value;
    }
    if (total <= 0.0 || !isfinite(total)) {
        return -1;
    }
    for (i = 0; i < model->n_classes; i++) {
        probabilities[i] /= total;
    }
    return 0;
}

/* ------------------------------------------------------------------------- */
/* Tiny string builder / JSON                                                */
/* ------------------------------------------------------------------------- */

static int re_sbuf_reserve(re_sbuf *buffer, size_t extra) {
    size_t needed;
    size_t capacity;
    char *data;

    if (buffer->failed) {
        return 0;
    }
    if (extra > (size_t)-1 - buffer->len) {
        buffer->failed = 1;
        return 0;
    }
    needed = buffer->len + extra;
    if (needed <= buffer->cap) {
        return 1;
    }
    capacity = buffer->cap == 0 ? 256 : buffer->cap;
    while (capacity < needed) {
        if (capacity > ((size_t)-1) / 2) {
            buffer->failed = 1;
            return 0;
        }
        capacity *= 2;
    }
    data = (char *)realloc(buffer->data, capacity);
    if (data == NULL) {
        buffer->failed = 1;
        return 0;
    }
    buffer->data = data;
    buffer->cap = capacity;
    return 1;
}

static int re_sbuf_append(re_sbuf *buffer, const char *text, size_t length) {
    if (!re_sbuf_reserve(buffer, length + 1)) {
        return 0;
    }
    memcpy(buffer->data + buffer->len, text, length);
    buffer->len += length;
    buffer->data[buffer->len] = '\0';
    return 1;
}

static int re_sbuf_puts(re_sbuf *buffer, const char *text) {
    return re_sbuf_append(buffer, text, strlen(text));
}

static int re_sbuf_printf(re_sbuf *buffer, const char *format, ...) {
    va_list ap;
    va_list ap_copy;
    int needed;

    if (buffer->failed) {
        return 0;
    }

    va_start(ap, format);
    va_copy(ap_copy, ap);
    needed = vsnprintf(NULL, 0, format, ap);
    va_end(ap);
    if (needed < 0) {
        va_end(ap_copy);
        buffer->failed = 1;
        return 0;
    }
    if (!re_sbuf_reserve(buffer, (size_t)needed + 1)) {
        va_end(ap_copy);
        return 0;
    }
    vsnprintf(buffer->data + buffer->len, buffer->cap - buffer->len, format, ap_copy);
    va_end(ap_copy);
    buffer->len += (size_t)needed;
    return 1;
}

static int re_sbuf_number(re_sbuf *buffer, double value) {
    char text[64];
    int length;
    int i;

    if (!isfinite(value)) {
        return re_sbuf_puts(buffer, "null");
    }
    length = snprintf(text, sizeof(text), "%.15g", value);
    if (length < 0 || (size_t)length >= sizeof(text)) {
        return re_sbuf_puts(buffer, "null");
    }
    /* Keep JSON valid even if the host process selected a comma locale. */
    for (i = 0; i < length; i++) {
        if (text[i] == ',') {
            text[i] = '.';
        }
    }
    return re_sbuf_append(buffer, text, (size_t)length);
}

static int re_sbuf_json_string(re_sbuf *buffer, const char *text) {
    const unsigned char *p;
    if (!re_sbuf_puts(buffer, "\"")) {
        return 0;
    }
    if (text == NULL) {
        text = "";
    }
    for (p = (const unsigned char *)text; *p != '\0'; p++) {
        switch (*p) {
        case '"':
            if (!re_sbuf_puts(buffer, "\\\"")) return 0;
            break;
        case '\\':
            if (!re_sbuf_puts(buffer, "\\\\")) return 0;
            break;
        case '\b':
            if (!re_sbuf_puts(buffer, "\\b")) return 0;
            break;
        case '\f':
            if (!re_sbuf_puts(buffer, "\\f")) return 0;
            break;
        case '\n':
            if (!re_sbuf_puts(buffer, "\\n")) return 0;
            break;
        case '\r':
            if (!re_sbuf_puts(buffer, "\\r")) return 0;
            break;
        case '\t':
            if (!re_sbuf_puts(buffer, "\\t")) return 0;
            break;
        default:
            if (*p < 0x20) {
                if (!re_sbuf_printf(buffer, "\\u%04x", (unsigned)*p)) return 0;
            } else {
                if (!re_sbuf_append(buffer, (const char *)p, 1)) return 0;
            }
            break;
        }
    }
    return re_sbuf_puts(buffer, "\"");
}

/* ------------------------------------------------------------------------- */
/* Public prediction API                                                     */
/* ------------------------------------------------------------------------- */

int re_predict_full(const re_model *model,
                    const char *city,
                    const char *neighborhood,
                    const char *property,
                    double building_size,
                    double land_size,
                    int rooms,
                    int construction_year,
                    int floor,
                    int total_floors,
                    int unit_per_floor,
                    int elevator,
                    int parking,
                    int warehouse,
                    int balcony,
                    int rebuilt,
                    int pool,
                    int business_deed,
                    int lang,
                    char **out_json,
                    char *error,
                    size_t error_size) {
    char city_buffer[256];
    char neighborhood_buffer[256];
    char property_buffer[256];
    float features[RE_FEATURE_COUNT];
    double probabilities[RE_MAX_CLASSES];
    double medians[RE_MAX_CLASSES];
    double estimated_price = NAN;
    double weight = 0.0;
    double weighted_sum = 0.0;
    uint32_t best = 0;
    uint32_t i;
    re_sbuf json;

    if (error != NULL && error_size > 0) {
        error[0] = '\0';
    }
    if (out_json == NULL) {
        re_set_error(error, error_size, "out_json must not be NULL.");
        return -1;
    }
    *out_json = NULL;
    if (model == NULL) {
        re_set_error(error, error_size, "Model is NULL.");
        return -1;
    }
    if (!isfinite(building_size) || building_size <= 0.0) {
        re_set_error(error, error_size, "building_size must be a positive number.");
        return -1;
    }
    if (lang != RE_LANG_FA && lang != RE_LANG_EN) {
        re_set_error(error, error_size, "lang must be RE_LANG_FA or RE_LANG_EN.");
        return -1;
    }

    re_resolve_place(model, RE_CITY_ALIASES,
                     sizeof(RE_CITY_ALIASES) / sizeof(RE_CITY_ALIASES[0]),
                     city, RE_CAT_CITY, "tehran", city_buffer, sizeof(city_buffer));

    if (neighborhood == NULL || *neighborhood == '\0') {
        neighborhood_buffer[0] = '\0';
    } else {
        re_resolve_place(model, RE_NEIGHBORHOOD_ALIASES,
                         sizeof(RE_NEIGHBORHOOD_ALIASES) / sizeof(RE_NEIGHBORHOOD_ALIASES[0]),
                         neighborhood, RE_CAT_NEIGHBORHOOD, "",
                         neighborhood_buffer, sizeof(neighborhood_buffer));
    }

    re_resolve_place(model, RE_PROPERTY_ALIASES,
                     sizeof(RE_PROPERTY_ALIASES) / sizeof(RE_PROPERTY_ALIASES[0]),
                     property, RE_CAT_CAT3, "apartment-sell",
                     property_buffer, sizeof(property_buffer));

    re_build_features(model, building_size, land_size, rooms, construction_year,
                      floor, total_floors, unit_per_floor,
                      elevator, parking, warehouse,
                      balcony, rebuilt, pool, business_deed,
                      city_buffer,
                      neighborhood_buffer[0] == '\0' ? NULL : neighborhood_buffer,
                      property_buffer,
                      features);

    if (re_predict_probabilities(model, features, probabilities) != 0) {
        re_set_error(error, error_size, "Model inference failed.");
        return -1;
    }

    for (i = 1; i < model->n_classes; i++) {
        if (probabilities[i] > probabilities[best]) {
            best = i;
        }
    }
    for (i = 0; i < model->n_classes; i++) {
        medians[i] = model->class_median[i];
        if (isfinite(medians[i])) {
            weighted_sum += probabilities[i] * medians[i];
            weight += probabilities[i];
        }
    }
    if (weight > 0.0) {
        estimated_price = weighted_sum / weight;
    }

    memset(&json, 0, sizeof(json));
    if (!re_sbuf_puts(&json, "{")) goto json_failed;
    if (!re_sbuf_printf(&json, "\"ok\":true,\"class_id\":%u,", (unsigned)best)) goto json_failed;
    if (!re_sbuf_puts(&json, "\"label\":")) goto json_failed;
    if (!re_sbuf_json_string(&json, lang == RE_LANG_EN ? model->labels_en[best]
                                                       : model->labels_fa[best])) goto json_failed;
    if (!re_sbuf_puts(&json, ",\"label_fa\":")) goto json_failed;
    if (!re_sbuf_json_string(&json, model->labels_fa[best])) goto json_failed;
    if (!re_sbuf_puts(&json, ",\"label_en\":")) goto json_failed;
    if (!re_sbuf_json_string(&json, model->labels_en[best])) goto json_failed;
    if (!re_sbuf_puts(&json, ",\"probability\":")) goto json_failed;
    if (!re_sbuf_number(&json, probabilities[best])) goto json_failed;
    if (!re_sbuf_puts(&json, ",\"estimated_price\":")) goto json_failed;
    if (!re_sbuf_number(&json, estimated_price)) goto json_failed;
    if (!re_sbuf_puts(&json, ",\"typical_low\":")) goto json_failed;
    if (!re_sbuf_number(&json, model->class_tip_low[best])) goto json_failed;
    if (!re_sbuf_puts(&json, ",\"typical_high\":")) goto json_failed;
    if (!re_sbuf_number(&json, model->class_tip_high[best])) goto json_failed;
    if (!re_sbuf_puts(&json, ",\"currency\":\"IRT\"")) goto json_failed;
    if (!re_sbuf_printf(&json, ",\"lang\":\"%s\",\"format_version\":%u",
                        lang == RE_LANG_EN ? "en" : "fa",
                        (unsigned)model->format_version)) goto json_failed;
    if (!re_sbuf_puts(&json, ",\"probabilities\":[")) goto json_failed;
    for (i = 0; i < model->n_classes; i++) {
        if (i > 0 && !re_sbuf_puts(&json, ",")) goto json_failed;
        if (!re_sbuf_printf(&json, "{\"class_id\":%u,\"label\":", (unsigned)i)) goto json_failed;
        if (!re_sbuf_json_string(&json, lang == RE_LANG_EN ? model->labels_en[i]
                                                           : model->labels_fa[i])) goto json_failed;
        if (!re_sbuf_puts(&json, ",\"label_fa\":")) goto json_failed;
        if (!re_sbuf_json_string(&json, model->labels_fa[i])) goto json_failed;
        if (!re_sbuf_puts(&json, ",\"label_en\":")) goto json_failed;
        if (!re_sbuf_json_string(&json, model->labels_en[i])) goto json_failed;
        if (!re_sbuf_puts(&json, ",\"probability\":")) goto json_failed;
        if (!re_sbuf_number(&json, probabilities[i])) goto json_failed;
        if (!re_sbuf_puts(&json, "}")) goto json_failed;
    }
    if (!re_sbuf_puts(&json, "]}")) goto json_failed;

    *out_json = json.data;
    return 0;

json_failed:
    free(json.data);
    re_set_error(error, error_size, "Out of memory while building JSON response.");
    return -1;
}

int re_predict_simple(const re_model *model,
                      const char *city,
                      const char *neighborhood,
                      const char *property,
                      double building_size,
                      int rooms,
                      int construction_year,
                      int floor,
                      int elevator,
                      int parking,
                      int warehouse,
                      int lang,
                      char **out_json,
                      char *error,
                      size_t error_size) {
    return re_predict_full(model, city, neighborhood, property,
                           building_size, NAN,
                           rooms, construction_year, floor,
                           -1, -1,
                           elevator, parking, warehouse,
                           -1, -1, -1, -1,
                           lang, out_json, error, error_size);
}

void re_free_string(char *text) {
    free(text);
}

const char *re_version(void) {
    return "real-estate-ffi/1.0.0";
}
