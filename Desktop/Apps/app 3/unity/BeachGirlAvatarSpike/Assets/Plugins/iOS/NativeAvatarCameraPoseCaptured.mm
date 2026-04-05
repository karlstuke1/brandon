#import <Foundation/Foundation.h>

extern "C" void NativeAvatarCameraPoseCaptured(const char *json)
{
    NSString *payload = json != NULL ? [NSString stringWithUTF8String:json] : @"{}";
    [[NSNotificationCenter defaultCenter] postNotificationName:@"NativeAvatarCameraPoseCapturedNotification" object:payload];
}
