%% 간단한 척추기립근 sEMG 분석 예제
% 최소한의 코드로 sEMG 신호를 분석하는 예제

clear; clc; close all;

%% 1. 분석기 생성 (1000Hz 샘플링)
analyzer = sEMGAnalyzer(1000);

%% 2. 데이터 로드 방법

% 방법 1: 실제 데이터 파일에서 로드 (CSV 파일)
% data = readtable('your_semg_data.csv');
% semgData = data{:, 2};  % 두 번째 열이 sEMG 데이터라고 가정
% analyzer.loadData(semgData);

% 방법 2: 샘플 데이터 생성 (테스트용)
fprintf('샘플 데이터 생성 중...\n');
t = linspace(0, 60, 60000);  % 60초, 1000Hz
sampleData = 10 + 3*randn(size(t));  % 베이스라인

% 10회 반복 동작 추가
for i = 1:10
    startIdx = (i-1)*6000 + 1000;  % 6초마다, 1초 후 시작
    endIdx = startIdx + 2999;      % 3초 동작
    if endIdx <= length(sampleData)
        actionT = linspace(0, 2*pi, 3000);
        activation = 50 * exp(-actionT/2) .* sin(actionT);
        sampleData(startIdx:endIdx) = sampleData(startIdx:endIdx) + activation;
    end
end

% 잡음 추가
sampleData = sampleData + 2*sin(2*pi*60*t) + randn(size(t));

analyzer.loadData(sampleData);

%% 3. 분석 실행 (한 번에)
fprintf('sEMG 신호 분석 중...\n');

analyzer.preprocessData();           % 신호 전처리
analyzer.segmentData(10);           % 10회 동작으로 분할
analyzer.normalizeSegments();       % 길이 정규화
analyzer.calculateStatistics();     % 통계 계산

%% 4. 결과 시각화 및 저장
analyzer.plotResults('SavePath', 'simple_semg_results.png');
analyzer.exportStatistics('simple_semg_stats.csv');

%% 5. 결과 요약 출력
analyzer.printSummary();

%% 6. 주요 결과 확인
stats = analyzer.statistics;

fprintf('\n=== 주요 결과 ===\n');
fprintf('Shaded Error Bar: 평균 ± 표준편차 영역으로 표시\n');
fprintf('Envelope: 최대-최소 범위로 표시\n');
fprintf('평균 진폭 범위: %.2f ~ %.2f μV\n', min(stats.mean), max(stats.mean));
fprintf('최대 활성화: %.2f μV\n', max(stats.max));
fprintf('평균 변동성: %.2f μV\n', mean(stats.std));

fprintf('\n분석 완료! 다음 파일들이 생성되었습니다:\n');
fprintf('- simple_semg_results.png (4개 서브플롯 시각화)\n');
fprintf('- simple_semg_stats.csv (모든 통계값)\n');