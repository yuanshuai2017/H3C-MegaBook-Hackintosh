#import <Metal/Metal.h>
__attribute__((constructor))
static void preload_metal(void) {
    @autoreleasepool { (void)MTLCreateSystemDefaultDevice(); }
}
