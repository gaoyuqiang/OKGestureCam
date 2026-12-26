//
//  Tool.h
//  TestEnglish
//
//  Created by gaoqingfang on 2022/4/30.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface Tool : NSObject

// 弹toast
+ (void)showToast:(NSString *)text;
+ (void)showToast:(NSString *)text inView:(UIView *)superView;

@end

NS_ASSUME_NONNULL_END
