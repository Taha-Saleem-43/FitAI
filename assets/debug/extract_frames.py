import cv2
import os

video_files = [r"assets/debug/pushup.mp4", r"assets/debug/pushup2.mp4"]
base_out_dir = r"assets/debug/frames"
os.makedirs(base_out_dir, exist_ok=True)

for video_path in video_files:
  if not os.path.exists(video_path):
    print(f"Skipping {video_path} - not found")
    continue

  print(f"\n=== Processing {video_path} ===")
  out_dir = os.path.join(base_out_dir, os.path.splitext(os.path.basename(video_path))[0])
  os.makedirs(out_dir, exist_ok=True)

  cap = cv2.VideoCapture(video_path)
  frame_count = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
  fps = cap.get(cv2.CAP_PROP_FPS) or 0.0
  width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
  height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
  duration = (frame_count / fps) if fps else 0.0

  print(f"frames={frame_count} fps={fps:.2f} size={width}x{height} duration={duration:.2f}s")

  indices = [
      0,
      int(frame_count * 0.1),
      int(frame_count * 0.2),
      int(frame_count * 0.35),
      int(frame_count * 0.5),
      int(frame_count * 0.65),
      int(frame_count * 0.8),
      max(0, frame_count - 1),
  ]
  indices = sorted(set(i for i in indices if 0 <= i < frame_count))

  for idx_i, frame_idx in enumerate(indices):
      cap.set(cv2.CAP_PROP_POS_FRAMES, frame_idx)
      ok, frame = cap.read()
      if not ok:
          print(f"failed frame {frame_idx}")
          continue
      out_path = os.path.join(out_dir, f"frame_{idx_i:02d}_{frame_idx}.jpg")
      cv2.imwrite(out_path, frame)
      print(f"saved {out_path}")

  cap.release()

print("\n=== Done extracting frames ===")
