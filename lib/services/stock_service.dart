import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart';

class StockService {
  late Interpreter _interpreter;
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  Future<void> loadModel() async {
    try {
      final options = InterpreterOptions();
      // On Android, we might need to use NnApiDelegate
      // options.addDelegate(NnApiDelegate()); 
      
      _interpreter = await Interpreter.fromAsset('assets/model/stock_model.tflite', options: options);
      _isLoaded = true;
      print('Model loaded successfully');
    } catch (e) {
      print('Error loading model: $e');
      _isLoaded = false;
    }
  }

  // Expecting 10 past values
  Future<double> predict(List<double> inputValues) async {
    if (!_isLoaded) {
      await loadModel();
    }
    
    if (!_isLoaded || inputValues.length != 10) {
      print("Model not loaded or invalid input length");
      return 0.0;
    }

    // Input shape: [1, 1, 10] based on the python script: (samples, time steps, features)
    // Actually the python script reshaped to (samples, 1, features) where features=look_back=10
    // Wait, let's check python script again:
    // model.add(LSTM(50, input_shape=(1, look_back)))
    // X = np.reshape(X, (X.shape[0], 1, X.shape[1])) -> (samples, 1, 10)
    // So input tensor should be [1, 1, 10]
    
    var input = [inputValues]; // [1, 10] - wait, if input_shape is (1, 10)
    
    // In TFLite, the input shape should match exactly what the model expects.
    // Let's try to pass [1, 1, 10]
    var inputTensor = inputValues.reshape([1, 1, 10]);
    
    var output = List.filled(1 * 1, 0.0).reshape([1, 1]);

    _interpreter.run(inputTensor, output);
    
    return output[0][0];
  }
  
  void close() {
    if (_isLoaded) {
      _interpreter.close();
    }
  }
}
