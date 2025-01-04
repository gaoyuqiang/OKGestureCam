#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <Vision/Vision.h>
#import "ViewController.h"

@interface ViewController () <AVCaptureVideoDataOutputSampleBufferDelegate>

@property (nonatomic, strong) AVCaptureSession *captureSession;
@property (nonatomic, strong) AVCaptureVideoPreviewLayer *previewLayer;
@property (nonatomic, strong) CALayer *overlayLayer;

@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [self setupCamera];
}

- (void)setupCamera {
    self.captureSession = [[AVCaptureSession alloc] init];
    self.captureSession.sessionPreset = AVCaptureSessionPresetHigh;
    
    // 设置摄像头输入
    AVCaptureDevice *camera = nil;
    NSArray *devices = [AVCaptureDevice devicesWithMediaType:AVMediaTypeVideo];
    for (AVCaptureDevice *device in devices) {
        if (device.position == AVCaptureDevicePositionFront) { // 选择前置摄像头
            camera = device;
            break;
        }
    }
    NSError *error = nil;
    AVCaptureDeviceInput *cameraInput = [[AVCaptureDeviceInput alloc] initWithDevice:camera error:&error];
    if (error) {
        NSLog(@"Failed to set up camera input: %@", error.localizedDescription);
        return;
    }
    if ([self.captureSession canAddInput:cameraInput]) {
        [self.captureSession addInput:cameraInput];
    }
    
    // 设置摄像头输出
    AVCaptureVideoDataOutput *videoOutput = [[AVCaptureVideoDataOutput alloc] init];
    [videoOutput setSampleBufferDelegate:self queue:dispatch_get_main_queue()];
    if ([self.captureSession canAddOutput:videoOutput]) {
        [self.captureSession addOutput:videoOutput];
    }
    
    // 设置视频预览层
    self.previewLayer = [[AVCaptureVideoPreviewLayer alloc] initWithSession:self.captureSession];
    self.previewLayer.frame = self.view.bounds;
    self.previewLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    [self.view.layer addSublayer:self.previewLayer];
    
    // 添加一个覆盖层用于绘制关键点
    self.overlayLayer = [CALayer layer];
    self.overlayLayer.frame = self.view.bounds;
    [self.view.layer addSublayer:self.overlayLayer];
    
    // 启动摄像头会话
    [self.captureSession startRunning];
}

#pragma mark - AVCaptureVideoDataOutputSampleBufferDelegate

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    // 获取视频帧
    CVPixelBufferRef pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
    if (!pixelBuffer) {
        return;
    }
    
    // 创建 Vision 请求
    VNDetectHumanHandPoseRequest *request = [[VNDetectHumanHandPoseRequest alloc] init];
    request.maximumHandCount = 1; // 支持检测多只手
    
    // 创建请求处理器
    VNImageRequestHandler *handler = [[VNImageRequestHandler alloc] initWithCVPixelBuffer:pixelBuffer options:@{}];
    
    NSError *error = nil;
    [handler performRequests:@[request] error:&error];
    
    if (error) {
        NSLog(@"Failed to perform hand pose detection: %@", error.localizedDescription);
        return;
    }
    
    // 清除之前的关键点图层
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.overlayLayer.sublayers makeObjectsPerformSelector:@selector(removeFromSuperlayer)];
    });
    
    // 处理检测结果
    NSArray<VNHumanHandPoseObservation *> *results = request.results;
    for (VNHumanHandPoseObservation *handObservation in results) {
        // 遍历所有关键点
        NSArray *allKeys = @[
            VNHumanHandPoseObservationJointNameThumbTip,
            VNHumanHandPoseObservationJointNameThumbCMC,
            VNHumanHandPoseObservationJointNameThumbMP,
            VNHumanHandPoseObservationJointNameThumbIP,

            VNHumanHandPoseObservationJointNameIndexTip,
            VNHumanHandPoseObservationJointNameMiddleTip,
            VNHumanHandPoseObservationJointNameRingTip,
            VNHumanHandPoseObservationJointNameLittleTip,
//            VNHumanHandPoseObservationJointNameWrist
        ];
        
        for (VNHumanHandPoseObservationJointName key in allKeys) {
            NSError *pointError = nil;
            VNRecognizedPoint *point = [handObservation recognizedPointForKey:key error:&pointError];
            if (pointError || !point || point.confidence < 0.5) {
                continue;
            }
            
            // 将关键点坐标从归一化的值转换为屏幕坐o
            NSLog(@"point location:%lf, %lf", point.location.x, point.location.y);
            
//            CGPoint normalizedPoint = CGPointMake(point.location.x, 1 - point.location.y); // Vision 的坐标系是倒置的
            CGPoint normalizedPoint = CGPointMake(1 - point.location.y, point.location.x); // Vision 的坐标系是倒置的
            CGPoint screenPoint = CGPointMake(normalizedPoint.x * self.view.bounds.size.width,
                                              normalizedPoint.y * self.view.bounds.size.height);
            
            // 在屏幕上绘制红点
            dispatch_async(dispatch_get_main_queue(), ^{
                CALayer *dotLayer = [CALayer layer];
                dotLayer.frame = CGRectMake(screenPoint.x - 5, screenPoint.y - 5, 10, 10);
                dotLayer.backgroundColor = UIColor.redColor.CGColor;
                dotLayer.cornerRadius = 5;
                [self.overlayLayer addSublayer:dotLayer];
            });
        }
        
        //就一个result
        break;
    }
}

BOOL arePointsAlmostCollinear(CGPoint p1, CGPoint p2, CGPoint p3, CGPoint p4, CGFloat tolerance) {
    // 计算斜率
    CGFloat slope12 = (p2.y - p1.y) / (p2.x - p1.x);
    CGFloat slope13 = (p3.y - p1.y) / (p3.x - p1.x);
    CGFloat slope14 = (p4.y - p1.y) / (p4.x - p1.x);
    
    // 判断斜率是否接近（差值小于 tolerance）
    if (fabs(slope12 - slope13) <= tolerance &&
        fabs(slope12 - slope14) <= tolerance) {
        return YES;
    }
    return NO;
}

@end
