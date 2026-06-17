import 'dart:io';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'dart:typed_data';

class TfliteResult {
  final String label;
  final double confidence;

  TfliteResult(this.label, this.confidence);
}

class TfliteService {
  Interpreter? _interpreter;
  List<String>? _labels;
  bool _isInit = false;

  Future<void> init() async {
    if (_isInit) return;
    try {
      _interpreter = await Interpreter.fromAsset('assets/models/plant_disease_model.tflite');
      final labelsData = await rootBundle.loadString('assets/models/labels.txt');
      _labels = labelsData.split('\n').where((l) => l.trim().isNotEmpty).toList();
      _isInit = true;
      print("TFLite Offline Model initialized successfully.");
    } catch (e) {
      print("Warning: TFLite Initialization failed (Model might not be trained/placed yet): $e");
      _isInit = false;
    }
  }

  Future<img.Image?> _preprocessImage(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    img.Image? decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    
    // Resize to 224x224 for MobileNetV2
    img.Image resized = img.copyResize(decoded, width: 224, height: 224);
    return resized;
  }

  Float32List _imageToByteListFloat32(img.Image image, int inputSize) {
    var convertedBytes = Float32List(1 * inputSize * inputSize * 3);
    var buffer = Float32List.view(convertedBytes.buffer);
    int pixelIndex = 0;
    
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        var pixel = image.getPixel(x, y);
        // MobileNetV2 requires normalization to [-1, 1] or [0, 1] depending on trained weights
        // Typical rescale=1./255 means [0, 1]
        buffer[pixelIndex++] = pixel.r / 255.0;
        buffer[pixelIndex++] = pixel.g / 255.0;
        buffer[pixelIndex++] = pixel.b / 255.0;
      }
    }
    return convertedBytes.buffer.asFloat32List();
  }

  Future<TfliteResult?> classifyImage(File imageFile) async {
    if (!_isInit || _interpreter == null || _labels == null || _labels!.isEmpty) {
      return null; // Offline model not available yet
    }

    try {
      final image = await _preprocessImage(imageFile);
      if (image == null) return null;

      final input = _imageToByteListFloat32(image, 224);
      final inputShape = _interpreter!.getInputTensor(0).shape; // e.g., [1, 224, 224, 3]
      final outputShape = _interpreter!.getOutputTensor(0).shape; // e.g., [1, NumClasses]

      // Determine num classes
      int numClasses = outputShape[1];
      var output = List.generate(1, (i) => List.filled(numClasses, 0.0));

      final inputTensor = input.reshape(inputShape);
      _interpreter!.run(inputTensor, output);

      final probabilities = output[0];
      
      double highestProb = 0;
      int highestIdx = 0;
      for (int i = 0; i < probabilities.length; i++) {
        if (probabilities[i] > highestProb) {
          highestProb = probabilities[i];
          highestIdx = i;
        }
      }

      String predictedLabel = _labels!.length > highestIdx ? _labels![highestIdx] : "Unknown";
      predictedLabel = predictedLabel.replaceAll('_', ' ');  // Clean formatting from PlantVillage
      
      return TfliteResult(predictedLabel, highestProb * 100);

    } catch (e) {
      print('TFLite Error: $e');
      return null;
    }
  }

  bool get isReady => _isInit;
}
