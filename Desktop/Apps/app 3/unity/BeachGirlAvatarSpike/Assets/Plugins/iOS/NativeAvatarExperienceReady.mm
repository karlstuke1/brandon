#import <Foundation/Foundation.h>

extern "C" void NativeAvatarExperienceReady(void)
{
    [[NSNotificationCenter defaultCenter] postNotificationName:@"NativeAvatarExperienceReadyNotification" object:nil];
}
