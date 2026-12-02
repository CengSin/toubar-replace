#include "MirrorFrameProcessing.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint32_t randomState = 0x544252;

static uint8_t nextByte(void) {
    randomState = randomState * 1664525 + 1013904223;
    return (uint8_t)(randomState >> 24);
}

static void checkLuminanceKeying(void) {
    enum { width = 9, height = 3, stride = width * 4 + 7 };
    uint8_t source[height * stride], expected[width * height * 4], output[sizeof(expected)];
    memset(source, 0x99, sizeof(source));
    for (size_t y = 0; y < height; y++) {
        for (size_t x = 0; x < width; x++) {
            uint8_t *pixel = source + y * stride + x * 4;
            pixel[0] = (uint8_t)(90 - x * 6);
            pixel[1] = (uint8_t)(13 * x + y);
            pixel[2] = (uint8_t)(45 * y);
            uint8_t *keyed = expected + (y * width + x) * 4;
            memcpy(keyed, pixel, 3);
            keyed[3] = pixel[0] > pixel[1] ? pixel[0] : pixel[1];
            if (pixel[2] > keyed[3]) { keyed[3] = pixel[2]; }
        }
    }
    TBRMirrorFrameCopyLuminanceKeyed(source, output, width, height, stride);
    assert(memcmp(output, expected, sizeof(expected)) == 0);
    TBRMirrorFrameApplyLuminanceAlpha(source, width, height, stride);
    for (size_t y = 0; y < height; y++) {
        assert(memcmp(source + y * stride, expected + y * width * 4, width * 4) == 0);
        for (size_t p = width * 4; p < stride; p++) { assert(source[y * stride + p] == 0x99); }
    }
}

int main(void) {
    checkLuminanceKeying();
    uint64_t digest = UINT64_C(14695981039346656037);
    TBRMirrorFrameProcessor *processor = TBRMirrorFrameProcessorCreate();
    assert(processor != NULL);
    size_t dimensions[][2] = {{1, 1}, {1, 60}, {160, 1}, {9, 7}, {160, 30},
                             {2008, 60}, {2300, 70}, {48, 35}, {8, 8}};
    for (size_t iteration = 0; iteration < 200; iteration++) {
        size_t width = iteration < 9 ? dimensions[iteration][0] : 1 + nextByte();
        size_t height = iteration < 9 ? dimensions[iteration][1] : 1 + nextByte() / 2;
        size_t count = width * height;
        uint8_t *pixels = malloc(count * 4);
        uint8_t *output = malloc(count * 4);
        assert(pixels != NULL && output != NULL);
        for (size_t index = 0; index < count; index++) {
            uint8_t alpha = iteration % 3 == 0 ? nextByte() : 255;
            for (size_t channel = 0; channel < 3; channel++) {
                pixels[index * 4 + channel] = (uint8_t)(nextByte() * alpha / 255);
            }
            pixels[index * 4 + 3] = alpha;
        }
        assert(TBRMirrorFrameProcess(processor, pixels, output, width, height, iteration % 2 ? 24 : 242));
        for (size_t index = 0; index < count; index++) {
            for (size_t channel = 0; channel < 3; channel++) {
                assert(output[index * 4 + channel] <= output[index * 4 + 3]);
            }
        }
        assert(!TBRMirrorFrameProcess(processor, pixels, output, 0, height, 24));
        assert(!TBRMirrorFrameProcess(processor, pixels, output, width, 4097, 24));
        for (size_t byte = 0; byte < count * 4; byte++) {
            digest = (digest ^ output[byte]) * UINT64_C(1099511628211);
        }
        free(output);
        free(pixels);
    }
    TBRMirrorFrameProcessorDestroy(processor);
    TBRMirrorFrameProcessorDestroy(NULL);
    assert(digest == UINT64_C(0xe6854d48b0fdf97e));
    puts("Mirror checks passed: padded BGRA keying and 200 byte-exact RGBA fixtures.");
    return 0;
}
