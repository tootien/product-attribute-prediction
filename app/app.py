import os
import argparse
import json
import torch
import torch.nn as nn
import torch.nn.functional as F
import pandas as pd
from transformers import AutoTokenizer, AutoModel
from torch.utils.data import DataLoader
from tqdm import tqdm

# Khởi tạo lại mô hình với cùng kiến trúc
class ClassifierModel(nn.Module):
    def __init__(self, model_name, num_noun_labels, num_type_labels):
        super(ClassifierModel, self).__init__()
        self.bert = AutoModel.from_pretrained(model_name)
        self.dropout = nn.Dropout(0.3)
        self.noun_classifier = nn.Linear(self.bert.config.hidden_size, num_noun_labels)
        self.type_classifier = nn.Linear(self.bert.config.hidden_size, num_type_labels)

    def forward(self, input_ids, attention_mask):
        outputs = self.bert(input_ids=input_ids, attention_mask=attention_mask)
        pooled_output = outputs.last_hidden_state[:, 0, :]
        pooled_output = self.dropout(pooled_output)

        logits_noun = self.noun_classifier(pooled_output)
        logits_type = self.type_classifier(pooled_output)
        return logits_noun, logits_type

def main():
    # Thiết lập parser
    parser = argparse.ArgumentParser(description="Model suggest Noun/Type")
    parser.add_argument("input", help="Input file in folder /app/data")
    parser.add_argument("--output", help="Output file in folder /app/data", default=None)

    # Phân tích các đối số
    args = parser.parse_args()

    # Xây dựng đường dẫn đầy đủ
    input_path = os.path.join("/app/data", args.input)
    
    # Nếu không có tên file output, tạo tên mặc định
    if args.output is None:
        base_name = os.path.splitext(args.input)[0]
        output_path = os.path.join("/app/data", f"{base_name}_classified.txt")
    else:
        output_path = os.path.join("/app/data", args.output)

    # Kiểm tra file đầu vào
    if not os.path.exists(input_path):
        print(f"Error: Input file not found {input_path}")
        return

    # Đọc dữ liệu
    try:
        df_test = pd.read_csv(input_path, sep="\t")
        df_test.fillna('', inplace=True)
    except Exception as e:
        print(f"Erro when read data: {e}")
        return

    # Load tokenizer và mô hình
    tokenizer = AutoTokenizer.from_pretrained("distilbert-base-uncased")

     # Load từ điển nhãn
    with open("/app/label_noun_dict.json", "r") as f:
        label_noun_dict = json.load(f)
    with open("/app/label_type_dict.json", "r") as f:
        label_type_dict = json.load(f)

    num_noun_labels = len(label_noun_dict)
    num_type_labels = len(label_type_dict)

    # Load mô hình và tham số đã train
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    model = ClassifierModel("distilbert-base-uncased", num_noun_labels, num_type_labels).to(device)
    model.load_state_dict(torch.load("/app/model.pt", map_location=device))
    model.eval()
   

    # Xử lý dữ liệu
    df_test["input_text"] = df_test["DESCRIPTION"] + " | " + df_test["MANUFACTURER_NAME"]
    test_encodings = tokenizer(list(df_test["input_text"]), truncation=True, padding=True, max_length=128)

    # Dataset class
    class NOUN_TYPE_Dataset(torch.utils.data.Dataset):
        def __init__(self, encodings):
            self.encodings = encodings

        def __len__(self):
            return len(self.encodings["input_ids"])

        def __getitem__(self, idx):
            item = {key: torch.tensor(val[idx]) for key, val in self.encodings.items()}
            return item

    # Tạo dataset và dataloader
    test_dataset = NOUN_TYPE_Dataset(test_encodings)
    test_loader = torch.utils.data.DataLoader(test_dataset, batch_size=64, shuffle=False)

    # Dự đoán
    threshold = 0.5  # Ngưỡng tin cậy
    all_preds_noun = []
    all_preds_type = []

    with torch.no_grad():
        for batch in tqdm(test_loader, desc="Predicting"):
            input_ids = batch["input_ids"]
            attention_mask = batch["attention_mask"]

            logits_noun, logits_type = model(input_ids, attention_mask)

            probs_noun = torch.softmax(logits_noun, dim=1)
            probs_type = torch.softmax(logits_type, dim=1)

            preds_noun = torch.argmax(probs_noun, dim=1).cpu().numpy()
            preds_type = torch.argmax(probs_type, dim=1).cpu().numpy()

            conf_noun = torch.max(probs_noun, dim=1).values.cpu().numpy()
            conf_type = torch.max(probs_type, dim=1).values.cpu().numpy()

            all_preds_noun.extend([list(label_noun_dict.keys())[i] if conf >= threshold else "" for i, conf in zip(preds_noun, conf_noun)])
            all_preds_type.extend([list(label_type_dict.keys())[i] if conf >= threshold else "" for i, conf in zip(preds_type, conf_type)])

    # Lưu kết quả
    df_test["Predicted_NOUN"] = all_preds_noun
    df_test["Predicted_TYPE"] = all_preds_type
    df_test.to_csv(output_path, sep="\t", index=False)
    
    #print(f"Đã lưu kết quả vào {output_path}")

if __name__ == "__main__":
    main()