FROM python:3.8

# Cài đặt các package cần thiết
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Tạo thư mục data
RUN mkdir -p /app/data

# Copy các file cần thiết
# COPY app.py /app/
# COPY model.pt /app/
# COPY label_noun_dict.json /app/
# COPY label_type_dict.json /app/
# COPY data/* /app/data/
WORKDIR /app

# Chạy ứng dụng khi container được khởi động
ENTRYPOINT  ["python", "app.py"]