#import <Foundation/Foundation.h>

extern "C" void NativeAvatarBridgeReady(void)
{
    [[NSNotificationCenter defaultCenter] postNotificationName:@"NativeAvatarBridgeReadyNotification" object:nil];
}
