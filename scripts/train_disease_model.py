import os
import tensorflow as tf
from tensorflow.keras.applications import MobileNetV2
from tensorflow.keras.layers import Dense, GlobalAveragePooling2D, Dropout
from tensorflow.keras.models import Model
from tensorflow.keras.preprocessing.image import ImageDataGenerator
from tensorflow.keras.optimizers import Adam
import json

# ==========================================
# CROPXPERT EDGE-AI TRAINING SCRIPT
# Model: MobileNetV2 
# Dataset: PlantVillage
# ==========================================

# 1. SETUP KAGGLE DATASET
# Ensure you have 'kaggle' pip package installed and your kaggle.json in ~/.kaggle/
# Run this to download the dataset in colab/local:
# !pip install kaggle
# !kaggle datasets download -d abdallahalbin/plantvillage-dataset -p ./data --unzip

dataset_dir = './data/plantvillage dataset/color'  # Update path depending on how kaggle unzips
img_size = (224, 224)
batch_size = 32
epochs = 15

def build_and_train_model():
    if not os.path.exists(dataset_dir):
        print(f"Error: Dataset not found at {dataset_dir}.")
        print("Please download the PlantVillage dataset from Kaggle and extract it there.")
        return

    print("Loading data...")
    datagen = ImageDataGenerator(
        rescale=1./255,
        rotation_range=20,
        width_shift_range=0.2,
        height_shift_range=0.2,
        horizontal_flip=True,
        validation_split=0.2
    )

    train_generator = datagen.flow_from_directory(
        dataset_dir,
        target_size=img_size,
        batch_size=batch_size,
        class_mode='categorical',
        subset='training'
    )

    val_generator = datagen.flow_from_directory(
        dataset_dir,
        target_size=img_size,
        batch_size=batch_size,
        class_mode='categorical',
        subset='validation'
    )

    # Save labels for Flutter
    labels = {v: k for k, v in train_generator.class_indices.items()}
    with open('labels.txt', 'w') as f:
        for idx in range(len(labels)):
            f.write(f"{labels[idx]}\n")
    print("Labels saved to labels.txt")

    print("Building MobileNetV2 model...")
    base_model = MobileNetV2(weights='imagenet', include_top=False, input_shape=(224, 224, 3))
    
    # Freeze the base model initially
    base_model.trainable = False

    x = base_model.output
    x = GlobalAveragePooling2D()(x)
    x = Dropout(0.2)(x)
    predictions = Dense(train_generator.num_classes, activation='softmax')(x)

    model = Model(inputs=base_model.input, outputs=predictions)

    model.compile(optimizer=Adam(learning_rate=0.001), 
                  loss='categorical_crossentropy', 
                  metrics=['accuracy'])

    print("Training model (Transfer Learning)...")
    model.fit(
        train_generator,
        epochs=epochs,
        validation_data=val_generator
    )

    print("Converting to TensorFlow Lite...")
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    converter.optimizations = [tf.lite.Optimize.DEFAULT] # Quantization to reduce size
    tflite_model = converter.convert()

    with open('plant_disease_model.tflite', 'wb') as f:
        f.write(tflite_model)
    
    print("Optimization Complete!")
    print("Created: plant_disease_model.tflite and labels.txt")
    print("Move these files to your Flutter assets/models/ folder!")

if __name__ == '__main__':
    build_and_train_model()
