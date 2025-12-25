import numpy as np
import tensorflow as tf
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import LSTM, Dense
import requests
import json
import os

# 1. Generate Dummy Data (Sin wive with noise) for demonstration
# In a real scenario, use yfinance or alpha_vantage
def generate_data(n=1000):
    x = np.linspace(0, 100, n)
    y = np.sin(x) + np.random.normal(0, 0.1, n)
    return y

data = generate_data()

# 2. Preprocess Data
def create_dataset(dataset, look_back=10):
    X, Y = [], []
    for i in range(len(dataset) - look_back - 1):
        a = dataset[i:(i + look_back)]
        X.append(a)
        Y.append(dataset[i + look_back])
    return np.array(X), np.array(Y)

look_back = 10
X, Y = create_dataset(data, look_back)

# Reshape input to be [samples, time steps, features]
X = np.reshape(X, (X.shape[0], 1, X.shape[1]))

# 3. Build LSTM Model
model = Sequential()
model.add(LSTM(50, input_shape=(1, look_back)))
model.add(Dense(1))
model.compile(loss='mean_squared_error', optimizer='adam')

# 4. Train Model
model.fit(X, Y, epochs=5, batch_size=1, verbose=2)

# 5. Export to TFLite
converter = tf.lite.TFLiteConverter.from_keras_model(model)
converter.target_spec.supported_ops = [
  tf.lite.OpsSet.TFLITE_BUILTINS, # enable TensorFlow Lite ops.
  tf.lite.OpsSet.SELECT_TF_OPS # enable TensorFlow ops.
]
tflite_model = converter.convert()

# Ensure directory exists
script_dir = os.path.dirname(os.path.abspath(__file__))
output_dir = os.path.join(script_dir, '..', 'assets', 'model')
if not os.path.exists(output_dir):
    os.makedirs(output_dir)

output_path = os.path.join(output_dir, 'stock_model.tflite')
with open(output_path, 'wb') as f:
    f.write(tflite_model)

print(f"Model exported to {output_path}")
