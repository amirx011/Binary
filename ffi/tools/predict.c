/*
 * Tiny CLI used to smoke-test the C FFI without Flutter/Python.
 *
 * Build:
 *   cmake -S ffi -B ffi/build -DCMAKE_BUILD_TYPE=Release
 *   cmake --build ffi/build
 *
 * Run:
 *   ./ffi/build/real_estate_predict models/classifier.bin تهران 100 fa
 *   ./ffi/build/real_estate_predict models/classifier.bin tehran 100 en 2 1395 3 1 1 0
 *
 * Arguments:
 *   model_path city size lang [rooms] [construction_year] [floor]
 *              [elevator] [parking] [warehouse]
 */

#include "real_estate.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int parse_optional_int(int argc, char **argv, int index, int fallback) {
    if (index >= argc) {
        return fallback;
    }
    return atoi(argv[index]);
}

int main(int argc, char **argv) {
    const char *model_path;
    const char *city;
    const char *lang_text;
    double size;
    int rooms;
    int construction_year;
    int floor;
    int elevator;
    int parking;
    int warehouse;
    int lang;
    char error[512];
    char *json = NULL;
    re_model *model;
    int status;

    if (argc < 5) {
        fprintf(stderr,
                "usage: %s <model.bin> <city> <size> <fa|en> "
                "[rooms] [year] [floor] [elevator 0/1] [parking 0/1] [warehouse 0/1]\n",
                argv[0]);
        return 2;
    }

    model_path = argv[1];
    city = argv[2];
    size = atof(argv[3]);
    lang_text = argv[4];
    rooms = parse_optional_int(argc, argv, 5, 2);
    construction_year = parse_optional_int(argc, argv, 6, 1395);
    floor = parse_optional_int(argc, argv, 7, 0);
    elevator = parse_optional_int(argc, argv, 8, -1);
    parking = parse_optional_int(argc, argv, 9, -1);
    warehouse = parse_optional_int(argc, argv, 10, -1);
    lang = strcmp(lang_text, "en") == 0 ? RE_LANG_EN : RE_LANG_FA;

    model = re_model_load(model_path, error, sizeof(error));
    if (model == NULL) {
        fprintf(stderr, "load failed: %s\n", error);
        return 1;
    }

    status = re_predict_simple(model, city, NULL, NULL, size,
                               rooms, construction_year, floor,
                               elevator, parking, warehouse, lang,
                               &json, error, sizeof(error));
    if (status != 0) {
        fprintf(stderr, "predict failed: %s\n", error);
        re_model_free(model);
        return 1;
    }

    puts(json);
    re_free_string(json);
    re_model_free(model);
    return 0;
}
