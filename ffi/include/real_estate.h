#ifndef REAL_ESTATE_H
#define REAL_ESTATE_H

#include <stddef.h>
#include <stdint.h>

#if defined(_WIN32) && defined(RE_SHARED)
#  if defined(RE_BUILDING_LIBRARY)
#    define RE_API __declspec(dllexport)
#  else
#    define RE_API __declspec(dllimport)
#  endif
#elif defined(__GNUC__) && defined(RE_SHARED)
#  define RE_API __attribute__((visibility("default")))
#else
#  define RE_API
#endif

#ifdef __cplusplus
extern "C" {
#endif

#define RE_LANG_FA 0
#define RE_LANG_EN 1

typedef struct re_model re_model;

/*
 * Load a model exported by `python -m real_estate.models.export_ffi`.
 * Returns NULL on failure and writes a message into `error`.
 *
 * `path` is a UTF-8 file path. On Android/iOS/Flutter it is often easier to
 * load the asset bytes and call re_model_load_from_memory instead.
 */
RE_API re_model *re_model_load(const char *path, char *error, size_t error_size);

/*
 * Load a model from an in-memory buffer (e.g. a Flutter asset).
 * The buffer is copied into the model; it can be released immediately after
 * this call returns. Returns NULL on failure.
 */
RE_API re_model *re_model_load_from_memory(const void *data,
                                           size_t size,
                                           char *error,
                                           size_t error_size);

RE_API void re_model_free(re_model *model);

/*
 * Predict a price range for one property.
 *
 * city:            Persian name, English name, or slug (e.g. "tehran")
 * neighborhood:    Persian name, English name, slug, or NULL
 * property:        "apartment", "villa", "house", or a cat3 slug; NULL = apartment
 * building_size:   square meters, must be > 0
 * rooms:           number of bedrooms, -1 = unknown
 * construction_year: Jalali year, 0 = unknown
 * floor:           floor number, INT32_MIN = unknown (0 is valid)
 * elevator/parking/warehouse: 1 = yes, 0 = no, -1 = unknown
 * lang:            RE_LANG_FA or RE_LANG_EN
 *
 * On success returns 0 and stores a malloc'ed UTF-8 JSON document in
 * `*out_json` (free it with re_free_string). On failure returns -1 and
 * writes a message into `error`.
 */
RE_API int re_predict_simple(const re_model *model,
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
                             size_t error_size);

/*
 * Extended variant used by the Flutter form. Extra property details improve
 * the estimate when they are known:
 *
 * land_size:        plot/land area in m², NAN or <= 0 = unknown
 * total_floors:     total floors of the building, <= 0 = unknown
 * unit_per_floor:   units per floor, <= 0 = unknown
 * balcony/rebuilt/pool/business_deed: 1 = yes, 0 = no, -1 = unknown
 */
RE_API int re_predict_full(const re_model *model,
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
                           size_t error_size);

RE_API void re_free_string(char *text);

RE_API const char *re_version(void);

#ifdef __cplusplus
}
#endif

#endif /* REAL_ESTATE_H */
