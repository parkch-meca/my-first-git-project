# 척추기립근 sEMG 신호 분석 도구

척추기립근에 부착된 sEMG 센서로 취득한 반복적인 허리굽힘 동작 데이터를 분석하는 Python 도구입니다.

## 주요 기능

- **신호 전처리**: 고역통과, 저역통과, 노치 필터를 통한 잡음 제거
- **동작 주기 검출**: 임계값 또는 피크 기반 자동 동작 주기 분할
- **통계 분석**: 평균, 표준편차, 최소값, 최대값, envelope 계산
- **시각화**: Shaded error bar, envelope, 개별 주기 등 다양한 그래프
- **데이터 내보내기**: CSV 형태로 통계값 저장

## 설치 방법

1. 필요한 패키지 설치:
```bash
pip install -r requirements.txt
```

## 사용 방법

### 1. 기본 사용법

```python
from semg_analysis import sEMGAnalyzer

# 분석기 초기화
analyzer = sEMGAnalyzer(sampling_rate=1000)

# 데이터 로드 (numpy array, list, pandas Series 가능)
analyzer.load_data(your_semg_data)

# 신호 전처리
analyzer.preprocess_data()

# 10회 반복 동작으로 분할
analyzer.segment_data(num_cycles=10)

# 세그먼트 길이 정규화
analyzer.normalize_segments()

# 통계값 계산
analyzer.calculate_statistics()

# 결과 시각화
analyzer.plot_results(save_path='results.png')

# 통계값 저장
analyzer.export_statistics('statistics.csv')
```

### 2. 파일에서 데이터 로드

```python
from simple_usage_example import analyze_real_data

# CSV, TXT, NPY 파일 지원
analyzer = analyze_real_data('your_data.csv', sampling_rate=1000, num_cycles=10)
```

### 3. 샘플 데이터로 테스트

```python
python simple_usage_example.py
```

## 파일 구조

- `semg_analysis.py`: 메인 분석 클래스
- `simple_usage_example.py`: 간단한 사용 예제
- `requirements.txt`: 필요한 패키지 목록
- `README.md`: 사용법 설명

## 분석 결과

### 시각화 결과
1. **개별 동작 주기와 평균**: 모든 개별 주기와 평균 신호
2. **Shaded Error Bar**: 평균 ± 표준편차로 표시된 변동성
3. **Envelope**: 최대-최소 범위와 극값
4. **박스플롯**: 주요 시점에서의 분포

### 통계값
- 평균 (Mean)
- 표준편차 (Standard Deviation)
- 최소값 (Min)
- 최대값 (Max)
- 중앙값 (Median)
- 25%, 75% 분위수
- Envelope (상한/하한)
- 개별 주기 데이터

## 매개변수 설정

### 신호 전처리
```python
analyzer.preprocess_data(
    highpass_freq=20,    # 고역통과 필터 (Hz)
    lowpass_freq=450,    # 저역통과 필터 (Hz)
    notch_freq=60        # 노치 필터 (Hz, 전원 잡음)
)
```

### 동작 주기 검출
```python
analyzer.segment_data(
    num_cycles=10,           # 예상 반복 횟수
    method='threshold'       # 'threshold' 또는 'peak'
)
```

## 지원 파일 형식

- **CSV**: 첫 번째 열을 sEMG 데이터로 인식
- **TXT**: 단일 열 텍스트 데이터
- **NPY**: NumPy 바이너리 파일

## 예제 출력

```
=== 분석 결과 요약 ===
총 데이터 길이: 60000 샘플
분할된 동작 주기: 10개
정규화된 세그먼트 길이: 2000 샘플
전체 평균 진폭: 45.23 μV
최대 진폭: 89.45 μV
최소 진폭: 12.34 μV
평균 표준편차: 8.76 μV

동작 주기별 특성:
  주기 1: 평균 44.12 μV, 최대 87.23 μV
  주기 2: 평균 46.34 μV, 최대 91.67 μV
  ...
```

## 주의사항

1. **샘플링 주파수**: 실제 데이터의 샘플링 주파수를 정확히 설정하세요
2. **동작 주기 수**: 실제 반복 횟수에 맞게 `num_cycles` 설정
3. **필터 설정**: 실험 환경에 맞게 필터 주파수 조정 가능
4. **데이터 형식**: 지원되는 파일 형식 확인

## 문제 해결

### 동작 주기 검출이 잘 안되는 경우
- `method='peak'`로 변경 시도
- `threshold_percentile` 값 조정 (기본값: 10)
- 수동으로 동작 구간 지정

### 메모리 부족 오류
- 데이터를 작은 단위로 분할하여 처리
- `target_length` 매개변수로 정규화 길이 조정

## 라이선스

이 코드는 연구 및 교육 목적으로 자유롭게 사용할 수 있습니다.