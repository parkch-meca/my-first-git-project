%% 척추기립근 sEMG 신호 분석 예제
% 이 스크립트는 sEMGAnalyzer 클래스를 사용하여 
% 반복적인 허리굽힘 동작의 sEMG 신호를 분석합니다.

clear; clc; close all;

%% 1. 현실적인 sEMG 데이터 생성 (테스트용)
fprintf('=== 현실적인 sEMG 데이터 생성 ===\n');

% 샘플링 설정
samplingRate = 1000;  % 1000 Hz
duration = 60;        % 60초
t = linspace(0, duration, duration * samplingRate);

% 베이스라인 EMG 활동 (휴식시)
baseline = 10 + 3 * randn(size(t));  % 평균 10μV, 표준편차 3μV

% 10회 반복 허리굽힘 동작 신호 생성
semgSignal = baseline;
numCycles = 10;

for i = 1:numCycles
    startTime = (i-1) * 6 + 1;  % 6초마다 동작, 1초 후 시작
    actionDuration = 3;         % 3초 동작
    
    % 동작 시간 인덱스
    startIdx = round(startTime * samplingRate) + 1;
    endIdx = round((startTime + actionDuration) * samplingRate);
    
    if endIdx <= length(semgSignal)
        % 동작 주기 내 시간
        actionLength = endIdx - startIdx + 1;
        actionT = linspace(0, 2*pi, actionLength);
        
        % 척추기립근 활동 패턴 (굽힘-신전 동작)
        activationPattern = ...
            50 * exp(-actionT/2) .* sin(actionT) + ...      % 초기 활성화
            30 * sin(2*actionT + pi/4) + ...                % 보조 활동
            20 * exp(-(actionT-5).^2/2);                    % 신전시 활성화
        
        % 개별 동작마다 변동성 추가 (±20%)
        variation = abs(1 + 0.2 * randn());
        activationPattern = activationPattern * variation;
        
        % 근육 피로 효과 (후반부 동작일수록 약간 감소)
        fatigeFactor = 1 - (i-1) * 0.05;  % 5%씩 감소
        activationPattern = activationPattern * fatigeFactor;
        
        semgSignal(startIdx:endIdx) = semgSignal(startIdx:endIdx) + activationPattern;
    end
end

% 60Hz 전원 잡음 추가
powerNoise = 2 * sin(2 * pi * 60 * t);
semgSignal = semgSignal + powerNoise;

% 고주파 잡음 추가
highFreqNoise = 2 * randn(size(t));
semgSignal = semgSignal + highFreqNoise;

fprintf('샘플 데이터 생성 완료: %d 샘플, %.1f초\n', length(semgSignal), duration);

%% 2. sEMG 분석기 초기화 및 데이터 로드
fprintf('\n=== sEMG 분석 시작 ===\n');

% 분석기 생성
analyzer = sEMGAnalyzer(samplingRate);

% 데이터 로드
analyzer.loadData(semgSignal);

%% 3. 신호 전처리
analyzer.preprocessData('HighpassFreq', 20, 'LowpassFreq', 450, 'NotchFreq', 60);

%% 4. 동작 주기별 분할
analyzer.segmentData(numCycles, 'Method', 'threshold');

%% 5. 세그먼트 길이 정규화
analyzer.normalizeSegments();

%% 6. 통계값 계산
stats = analyzer.calculateStatistics();

%% 7. 결과 시각화
analyzer.plotResults('SavePath', 'matlab_semg_analysis_results.png');

%% 8. 통계값 내보내기
analyzer.exportStatistics('matlab_semg_statistics.csv');

%% 9. 결과 요약 출력
analyzer.printSummary();

%% 10. 추가 분석 및 시각화

% 원본 신호와 필터링된 신호 비교
figure('Position', [100, 100, 1200, 400]);

subplot(2, 1, 1);
plot(t, analyzer.rawData);
title('원본 sEMG 신호');
xlabel('시간 (초)');
ylabel('진폭 (μV)');
grid on;

subplot(2, 1, 2);
plot(t, analyzer.filteredData);
title('필터링된 sEMG 신호');
xlabel('시간 (초)');
ylabel('진폭 (μV)');
grid on;

sgtitle('신호 전처리 결과 비교', 'FontSize', 14, 'FontWeight', 'bold');

%% 11. 동작 주기별 상세 분석

fprintf('\n=== 동작 구간별 특성 분석 ===\n');

% 주요 구간별 분석
phases = {
    [0, 20], '초기 활성화';
    [20, 40], '굽힘 진행';
    [40, 60], '최대 굽힘';
    [60, 80], '신전 시작';
    [80, 100], '복귀 완료'
};

timePercent = linspace(0, 100, length(stats.mean));

for i = 1:size(phases, 1)
    phaseRange = phases{i, 1};
    phaseName = phases{i, 2};
    
    % 해당 구간의 인덱스 찾기
    startIdx = find(timePercent >= phaseRange(1), 1, 'first');
    endIdx = find(timePercent <= phaseRange(2), 1, 'last');
    
    if ~isempty(startIdx) && ~isempty(endIdx)
        phaseMean = mean(stats.mean(startIdx:endIdx));
        phaseMax = max(stats.max(startIdx:endIdx));
        phaseStd = mean(stats.std(startIdx:endIdx));
        
        fprintf('%s (%d-%d%%): 평균 %6.2f μV | 최대 %6.2f μV | 변동성 %5.2f μV\n', ...
                phaseName, phaseRange(1), phaseRange(2), phaseMean, phaseMax, phaseStd);
    end
end

% 피크 활성화 시점 찾기
[~, peakIdx] = max(abs(stats.mean));
peakTime = timePercent(peakIdx);
peakValue = stats.mean(peakIdx);

fprintf('\n=== 최대 활성화 시점 ===\n');
fprintf('시점: %.1f%% (동작 주기의 %.1f%% 지점)\n', peakTime, peakTime);
fprintf('진폭: %.3f μV\n', peakValue);

% Envelope 특성
envelopeRange = stats.max - stats.min;
fprintf('\n=== Envelope 특성 ===\n');
fprintf('평균 Envelope 범위: %.2f μV\n', mean(envelopeRange));
fprintf('최대 Envelope 범위: %.2f μV\n', max(envelopeRange));
fprintf('최소 Envelope 범위: %.2f μV\n', min(envelopeRange));

%% 12. 개별 주기 비교 시각화

figure('Position', [100, 100, 1200, 800]);

% 상위 4개 서브플롯에 개별 주기들 표시
for i = 1:min(4, size(stats.individualCycles, 1))
    subplot(2, 2, i);
    plot(timePercent, stats.individualCycles(i, :), 'b-', 'LineWidth', 1.5);
    hold on;
    plot(timePercent, stats.mean, 'r--', 'LineWidth', 1);
    title(sprintf('동작 주기 %d', i));
    xlabel('정규화된 동작 주기 (%)');
    ylabel('sEMG 진폭 (μV)');
    legend('개별 주기', '전체 평균', 'Location', 'best');
    grid on;
end

sgtitle('개별 동작 주기 비교', 'FontSize', 14, 'FontWeight', 'bold');

fprintf('\n=== 분석 완료 ===\n');
fprintf('생성된 파일:\n');
fprintf('- matlab_semg_analysis_results.png (시각화 결과)\n');
fprintf('- matlab_semg_statistics.csv (통계값)\n');

%% 함수 정의 섹션

function semgData = loadSemgFromFile(filename)
    % CSV 파일에서 sEMG 데이터 로드
    % Input: filename - CSV 파일 경로
    % Output: semgData - sEMG 신호 데이터
    
    try
        data = readtable(filename);
        if size(data, 2) >= 2
            % 두 번째 열이 sEMG 데이터라고 가정
            semgData = data{:, 2};
        else
            % 첫 번째 열이 sEMG 데이터라고 가정
            semgData = data{:, 1};
        end
        fprintf('파일에서 데이터 로드 완료: %s\n', filename);
    catch ME
        error('파일 로드 실패: %s\n오류: %s', filename, ME.message);
    end
end

function analyzeRealData(filename)
    % 실제 데이터 파일 분석 함수
    % Input: filename - 데이터 파일 경로
    
    fprintf('=== 실제 데이터 분석: %s ===\n', filename);
    
    % 데이터 로드
    semgData = loadSemgFromFile(filename);
    
    % 분석 수행
    analyzer = sEMGAnalyzer(1000);  % 1000Hz 가정
    analyzer.loadData(semgData);
    analyzer.preprocessData();
    analyzer.segmentData(10);  % 10회 반복 가정
    analyzer.normalizeSegments();
    analyzer.calculateStatistics();
    analyzer.plotResults('SavePath', [filename, '_analysis_results.png']);
    analyzer.exportStatistics([filename, '_statistics.csv']);
    analyzer.printSummary();
end