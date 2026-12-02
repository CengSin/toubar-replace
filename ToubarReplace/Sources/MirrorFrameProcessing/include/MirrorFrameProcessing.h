#ifndef MirrorFrameProcessing_h
#define MirrorFrameProcessing_h

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct TBRMirrorFrameProcessor TBRMirrorFrameProcessor;

TBRMirrorFrameProcessor * _Nullable TBRMirrorFrameProcessorCreate(void);
void TBRMirrorFrameProcessorDestroy(TBRMirrorFrameProcessor * _Nullable processor);
bool TBRMirrorFrameProcess(
    TBRMirrorFrameProcessor * _Nonnull processor,
    const uint8_t * _Nonnull source,
    uint8_t * _Nonnull output,
    size_t width,
    size_t height,
    uint8_t foreground
);

void TBRMirrorFrameCopyLuminanceKeyed(
    const uint8_t * _Nonnull source,
    uint8_t * _Nonnull output,
    size_t width,
    size_t height,
    size_t bytesPerRow
);

void TBRMirrorFrameApplyLuminanceAlpha(
    uint8_t * _Nonnull pixels,
    size_t width,
    size_t height,
    size_t bytesPerRow
);

#endif
