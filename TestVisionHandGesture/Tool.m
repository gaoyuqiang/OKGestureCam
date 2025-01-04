//
//  Tool.m
//  TestEnglish
//
//  Created by gaoqingfang on 2022/4/30.
//

#import "Tool.h"

@implementation Tool

// 弹toast
+ (void)showToast:(NSString *)text{
    [Tool showToast:text inView:[UIApplication sharedApplication].keyWindow];
}

+ (void)showToast:(NSString *)text inView:(UIView *)superView {
    if (!superView) {
        return;
    }
    UILabel *label = [[UILabel alloc] init];
    label.font = [UIFont systemFontOfSize:17.f];
    label.text = text;
    label.textAlignment = NSTextAlignmentCenter;
    label.layer.masksToBounds = YES;
    label.textColor = [UIColor whiteColor];
    label.backgroundColor = [UIColor blackColor];
    CGSize labelSize = CGSizeMake(label.attributedText.size.width + 10, label.attributedText.size.height + 8);
    label.frame = CGRectMake((superView.bounds.size.width - labelSize.width)/2, (superView.bounds.size.height - labelSize.height)/2, labelSize.width, labelSize.height);
    label.layer.cornerRadius = 4;
    [superView addSubview:label];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [label removeFromSuperview];
    });
}

@end
