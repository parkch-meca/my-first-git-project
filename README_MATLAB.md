# 척추기립근 sEMG 신호 분석 도구 (MATLAB 버전)

척추기립근에 부착된 sEMG 센서로 취득한 반복적인 허리굽힘 동작 데이터를 분석하는 MATLAB 도구입니다.

## 주요 기능

- **신호 전처리**: 고역통과, 저역통과, 노치 필터를 통한 잡음 제거
- **동작 주기 검출**: 임계값 또는 피크 기반 자동 동작 주기 분할
- **통계 분석**: 평균, 표준편차, 최소값, 최대값, envelope 계산
- **시각화**: Shaded error bar, envelope, 개별 주기 등 다양한 그래프
- **데이터 내보내기**: CSV 형태로 통계값 저장

## 파일 구조

- `sEMGAnalyzer.m`: 메인 분석 클래스
- `example_semg_analysis.m`: 상세한 사용 예제
- `simple_semg_example.m`: 간단한 사용 예제
- `README_MATLAB.md`: 사용법 설명

## 시스템 요구사항

- MATLAB R2018b 이상 (권장: R2020a 이상)
- Signal Processing Toolbox
- Statistics and Machine Learning Toolbox (선택사항)

## 설치 방법

1. 모든 MATLAB 파일을 작업 디렉토리에 복사
2. MATLAB에서 해당 디렉토리로 이동
3. `addpath(pwd)`로 경로 추가 (선택사항)

## 사용 방법

### 1. 기본 사용법

```matlab
% 분석기 초기화 (1000Hz 샘플링)
analyzer = sEMGAnalyzer(1000);

% 데이터 로드
analyzer.loadData(your_semg_data);

% 신호 전처리
analyzer.preprocessData();

% 10회 반복 동작으로 분할
analyzer.segmentData(10);

% 세그먼트 길이 정규화
analyzer.normalizeSegments();

% 통계값 계산
analyzer.calculateStatistics();

% 결과 시각화
analyzer.plotResults('SavePath', 'results.png');

% 통계값 저장
analyzer.exportStatistics('statistics.csv');

% 결과 요약 출력
analyzer.printSummary();
```

### 2. CSV 파일에서 데이터 로드

```matlab
% CSV 파일 읽기
data = readtable('your_semg_data.csv');
semgData = data{:, 2};  % 두 번째 열이 sEMG 데이터라고 가정

% 분석 수행
analyzer = sEMGAnalyzer(1000);
analyzer.loadData(semgData);
analyzer.preprocessData();
analyzer.segmentData(10);
analyzer.normalizeSegments();
analyzer.calculateStatistics();
analyzer.plotResults();
```

### 3. 간단한 실행

```matlab
% 간단한 예제 실행
run('simple_semg_example.m');
```

### 4. 상세한 분석

```matlab
% 상세한 예제 실행
run('example_semg_analysis.m');
```

## 클래스 메서드

### sEMGAnalyzer 클래스

#### 생성자
- `sEMGAnalyzer(samplingRate)`: 분석기 초기화

#### 데이터 처리
- `loadData(data)`: sEMG 데이터 로드
- `preprocessData(varargin)`: 신호 전처리 (필터링)
- `segmentData(numCycles, varargin)`: 동작 주기별 분할
- `normalizeSegments(targetLength)`: 세그먼트 길이 정규화

#### 분석 및 출력
- `calculateStatistics()`: 통계값 계산
- `plotResults(varargin)`: 결과 시각화
- `exportStatistics(filename)`: CSV 파일로 통계값 저장
- `printSummary()`: 분석 결과 요약 출력

## 매개변수 설정

### 신호 전처리
```matlab
analyzer.preprocessData('HighpassFreq', 20, ...    % 고역통과 필터 (Hz)
                       'LowpassFreq', 450, ...     % 저역통과 필터 (Hz)
                       'NotchFreq', 60);           % 노치 필터 (Hz)
```

### 동작 주기 검출
```matlab
analyzer.segmentData(10, 'Method', 'threshold');   % 임계값 기반
analyzer.segmentData(10, 'Method', 'peak');        % 피크 기반
```

## 분석 결과

### 시각화 결과 (4개 서브플롯)
1. **개별 동작 주기와 평균**: 모든 개별 주기와 평균 신호
2. **Shaded Error Bar**: 평균 ± 표준편차로 표시된 변동성
3. **Envelope**: 최대-최소 범위와 극값
4. **박스플롯**: 주요 시점에서의 분포

### 통계값 (CSV 파일)
- 시간 백분율 (Time_Percent)
- 평균 (Mean)
- 표준편차 (Std)
- 최소값 (Min)
- 최대값 (Max)
- 중앙값 (Median)
- 25%, 75% 분위수 (Q25, Q75)
- 개별 주기 데이터 (Cycle_1, Cycle_2, ...)

## 예제 출력

```
=== 척추기립근 sEMG 분석 결과 요약 ===
총 데이터 길이: 60000 샘플
분할된 동작 주기: 10개
정규화된 세그먼트 길이: 3000 샘플
전체 평균 진폭: 12.45 μV
최대 진폭: 67.23 μV
최소 진폭: -5.67 μV
평균 표준편차: 8.92 μV

동작 주기별 특성:
  주기  1: 평균  12.34 μV, 최대  65.12 μV
  주기  2: 평균  11.89 μV, 최대  63.45 μV
  ...
```

## 고급 사용법

### 사용자 정의 필터 설정
```matlab
% 특별한 필터 설정이 필요한 경우
analyzer.preprocessData('HighpassFreq', 10, ...    % 더 낮은 고역통과
                       'LowpassFreq', 300, ...     % 더 낮은 저역통과
                       'NotchFreq', 50);           % 50Hz 전원 잡음
```

### 수동 세그먼트 길이 설정
```matlab
% 특정 길이로 정규화
analyzer.normalizeSegments(2000);  % 2000 샘플로 정규화
```

### 결과 접근
```matlab
% 통계값에 직접 접근
stats = analyzer.statistics;
meanSignal = stats.mean;
stdSignal = stats.std;
individualCycles = stats.individualCycles;

% 특정 주기 데이터 추출
cycle1 = stats.individualCycles(1, :);
cycle2 = stats.individualCycles(2, :);
```

## 문제 해결

### 동작 주기 검출이 잘 안되는 경우
```matlab
% 피크 기반 방법 시도
analyzer.segmentData(10, 'Method', 'peak');

% 또는 임계값 조정
analyzer.detectMovementCycles('Method', 'threshold', 'ThresholdPercentile', 15);
```

### 메모리 부족 오류
- 데이터를 작은 단위로 분할하여 처리
- `targetLength` 매개변수로 정규화 길이 조정

### 필터 오류
- 샘플링 주파수가 필터 주파수의 2배 이상인지 확인
- 나이퀴스트 주파수 제한 확인

## 데이터 형식

### 지원되는 입력 형식
- 숫자 벡터 (열 벡터 권장)
- CSV 파일 (readtable로 읽기)
- MAT 파일
- Excel 파일

### CSV 파일 형식 예제
```
Time_s,sEMG_uV
0.000,12.34
0.001,13.45
0.002,11.23
...
```

## 성능 최적화

### 대용량 데이터 처리
```matlab
% 데이터 다운샘플링 (필요시)
downsampledData = downsample(originalData, 2);  % 2배 다운샘플링

% 메모리 효율적인 처리
analyzer = sEMGAnalyzer(500);  % 낮은 샘플링 주파수로 시작
```

## 라이선스

이 코드는 연구 및 교육 목적으로 자유롭게 사용할 수 있습니다.

## 버전 히스토리

- v1.0: 초기 MATLAB 버전 릴리스
- 주요 기능: 신호 전처리, 동작 분할, 통계 분석, 시각화

## 연락처

문제나 개선 제안이 있으시면 이슈를 등록해 주세요.