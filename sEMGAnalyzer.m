classdef sEMGAnalyzer < handle
    % sEMGAnalyzer - 척추기립근 sEMG 신호 분석 클래스
    % 
    % 사용법:
    %   analyzer = sEMGAnalyzer(1000);  % 1000Hz 샘플링
    %   analyzer.loadData(semg_data);
    %   analyzer.preprocessData();
    %   analyzer.segmentData(10);
    %   analyzer.normalizeSegments();
    %   analyzer.calculateStatistics();
    %   analyzer.plotResults();
    
    properties
        samplingRate        % 샘플링 주파수 (Hz)
        rawData            % 원본 데이터
        filteredData       % 필터링된 데이터
        segmentedData      % 분할된 데이터 (cell array)
        statistics         % 통계값 구조체
    end
    
    methods
        function obj = sEMGAnalyzer(samplingRate)
            % 생성자
            % Input: samplingRate - 샘플링 주파수 (Hz)
            
            if nargin < 1
                samplingRate = 1000;
            end
            
            obj.samplingRate = samplingRate;
            obj.rawData = [];
            obj.filteredData = [];
            obj.segmentedData = {};
            obj.statistics = struct();
            
            fprintf('sEMG 분석기 초기화 완료 (샘플링 주파수: %d Hz)\n', samplingRate);
        end
        
        function loadData(obj, data)
            % 데이터 로드
            % Input: data - sEMG 신호 데이터 (벡터)
            
            obj.rawData = data(:);  % 열 벡터로 변환
            fprintf('데이터 로드 완료: %d 샘플\n', length(obj.rawData));
        end
        
        function preprocessData(obj, varargin)
            % 신호 전처리 (필터링)
            % Optional inputs:
            %   'HighpassFreq' - 고역통과 필터 차단주파수 (default: 20 Hz)
            %   'LowpassFreq'  - 저역통과 필터 차단주파수 (default: 450 Hz)
            %   'NotchFreq'    - 노치 필터 주파수 (default: 60 Hz)
            
            % 기본값 설정
            p = inputParser;
            addParameter(p, 'HighpassFreq', 20, @isnumeric);
            addParameter(p, 'LowpassFreq', 450, @isnumeric);
            addParameter(p, 'NotchFreq', 60, @isnumeric);
            parse(p, varargin{:});
            
            highpassFreq = p.Results.HighpassFreq;
            lowpassFreq = p.Results.LowpassFreq;
            notchFreq = p.Results.NotchFreq;
            
            if isempty(obj.rawData)
                error('데이터를 먼저 로드해주세요.');
            end
            
            % 나이퀴스트 주파수
            nyquist = obj.samplingRate / 2;
            
            % 고역통과 필터 (4차 버터워스)
            [b_high, a_high] = butter(4, highpassFreq/nyquist, 'high');
            filteredSignal = filtfilt(b_high, a_high, obj.rawData);
            
            % 저역통과 필터 (4차 버터워스)
            [b_low, a_low] = butter(4, lowpassFreq/nyquist, 'low');
            filteredSignal = filtfilt(b_low, a_low, filteredSignal);
            
            % 노치 필터 (60Hz 전원 잡음 제거)
            wo = notchFreq / nyquist;
            bw = wo / 35;  % 대역폭
            [b_notch, a_notch] = iirnotch(wo, bw);
            obj.filteredData = filtfilt(b_notch, a_notch, filteredSignal);
            
            fprintf('신호 전처리 완료\n');
        end
        
        function [starts, ends, rmsSignal] = detectMovementCycles(obj, varargin)
            % 반복 동작 주기 검출
            % Optional inputs:
            %   'Method' - 검출 방법 ('threshold' 또는 'peak', default: 'threshold')
            %   'ThresholdPercentile' - 임계값 백분위수 (default: 10)
            
            p = inputParser;
            addParameter(p, 'Method', 'threshold', @ischar);
            addParameter(p, 'ThresholdPercentile', 10, @isnumeric);
            parse(p, varargin{:});
            
            method = p.Results.Method;
            thresholdPercentile = p.Results.ThresholdPercentile;
            
            if isempty(obj.filteredData)
                error('데이터를 먼저 전처리해주세요.');
            end
            
            % RMS 신호 계산 (100ms 윈도우)
            windowSize = round(0.1 * obj.samplingRate);
            rmsSignal = sqrt(conv(obj.filteredData.^2, ones(windowSize,1)/windowSize, 'same'));
            
            if strcmp(method, 'threshold')
                % 임계값 기반 검출
                threshold = prctile(rmsSignal, thresholdPercentile);
                
                % 임계값을 넘는 구간 찾기
                aboveThreshold = rmsSignal > threshold;
                diffSignal = diff([0; aboveThreshold; 0]);
                
                starts = find(diffSignal == 1);
                ends = find(diffSignal == -1);
                
            elseif strcmp(method, 'peak')
                % 피크 기반 검출
                minDistance = round(2 * obj.samplingRate);  % 2초 최소 간격
                [~, peaks] = findpeaks(rmsSignal, 'MinPeakDistance', minDistance, ...
                                     'MinPeakProminence', std(rmsSignal) * 0.5);
                
                if length(peaks) > 1
                    midPoints = round((peaks(1:end-1) + peaks(2:end)) / 2);
                    starts = [1; midPoints];
                    ends = [midPoints; length(obj.filteredData)];
                else
                    starts = 1;
                    ends = length(obj.filteredData);
                end
            else
                error('지원되지 않는 방법입니다. threshold 또는 peak를 사용하세요.');
            end
        end
        
        function segmentData(obj, numCycles, varargin)
            % 데이터를 동작 주기별로 분할
            % Input: numCycles - 예상 반복 횟수
            % Optional inputs:
            %   'Method' - 분할 방법 ('threshold' 또는 'peak')
            
            p = inputParser;
            addParameter(p, 'Method', 'threshold', @ischar);
            parse(p, varargin{:});
            
            method = p.Results.Method;
            
            [starts, ends, ~] = obj.detectMovementCycles('Method', method);
            
            % 가장 긴 구간들을 선택
            durations = ends - starts + 1;
            
            if length(durations) >= numCycles
                [~, sortedIndices] = sort(durations, 'descend');
                selectedIndices = sort(sortedIndices(1:numCycles));
                selectedSegments = [starts(selectedIndices), ends(selectedIndices)];
            else
                % 전체 데이터를 균등하게 분할
                totalLength = length(obj.filteredData);
                segmentLength = floor(totalLength / numCycles);
                selectedSegments = zeros(numCycles, 2);
                for i = 1:numCycles
                    selectedSegments(i, 1) = (i-1) * segmentLength + 1;
                    selectedSegments(i, 2) = i * segmentLength;
                end
            end
            
            % 데이터 분할
            obj.segmentedData = cell(numCycles, 1);
            for i = 1:numCycles
                startIdx = selectedSegments(i, 1);
                endIdx = selectedSegments(i, 2);
                obj.segmentedData{i} = obj.filteredData(startIdx:endIdx);
            end
            
            fprintf('%d개 동작 주기로 분할 완료\n', length(obj.segmentedData));
        end
        
        function normalizeSegments(obj, targetLength)
            % 분할된 데이터를 동일한 길이로 정규화
            % Input: targetLength - 목표 길이 (선택사항, 기본값은 평균 길이)
            
            if isempty(obj.segmentedData)
                error('먼저 데이터를 분할해주세요.');
            end
            
            if nargin < 2
                lengths = cellfun(@length, obj.segmentedData);
                targetLength = round(mean(lengths));
            end
            
            normalizedSegments = cell(size(obj.segmentedData));
            for i = 1:length(obj.segmentedData)
                segment = obj.segmentedData{i};
                originalIndices = 1:length(segment);
                targetIndices = linspace(1, length(segment), targetLength);
                normalizedSegments{i} = interp1(originalIndices, segment, targetIndices);
            end
            
            obj.segmentedData = normalizedSegments;
            fprintf('모든 세그먼트를 %d 샘플로 정규화 완료\n', targetLength);
        end
        
        function stats = calculateStatistics(obj)
            % 통계값 계산
            
            if isempty(obj.segmentedData)
                error('먼저 데이터를 분할해주세요.');
            end
            
            % 2D 행렬로 변환 (각 행이 하나의 주기)
            dataMatrix = cell2mat(obj.segmentedData');
            
            % 통계값 계산
            obj.statistics.mean = mean(dataMatrix, 1);
            obj.statistics.std = std(dataMatrix, 0, 1);
            obj.statistics.min = min(dataMatrix, [], 1);
            obj.statistics.max = max(dataMatrix, [], 1);
            obj.statistics.median = median(dataMatrix, 1);
            obj.statistics.q25 = prctile(dataMatrix, 25, 1);
            obj.statistics.q75 = prctile(dataMatrix, 75, 1);
            obj.statistics.envelopeUpper = obj.statistics.max;
            obj.statistics.envelopeLower = obj.statistics.min;
            obj.statistics.individualCycles = dataMatrix;
            
            stats = obj.statistics;
            fprintf('통계값 계산 완료\n');
        end
        
        function plotResults(obj, varargin)
            % 결과 시각화
            % Optional inputs:
            %   'SavePath' - 저장 경로 (문자열)
            
            p = inputParser;
            addParameter(p, 'SavePath', '', @ischar);
            parse(p, varargin{:});
            
            savePath = p.Results.SavePath;
            
            if isempty(obj.statistics)
                error('먼저 통계값을 계산해주세요.');
            end
            
            % 시간축 생성 (정규화된 주기: 0-100%)
            timeNormalized = linspace(0, 100, length(obj.statistics.mean));
            
            % 그림 생성
            figure('Position', [100, 100, 1200, 900]);
            
            % 1. 개별 주기와 평균
            subplot(2, 2, 1);
            hold on;
            for i = 1:size(obj.statistics.individualCycles, 1)
                plot(timeNormalized, obj.statistics.individualCycles(i, :), ...
                     'Color', [0.7, 0.7, 1], 'LineWidth', 0.8);
            end
            plot(timeNormalized, obj.statistics.mean, 'r-', 'LineWidth', 2);
            xlabel('정규화된 동작 주기 (%)');
            ylabel('sEMG 진폭 (μV)');
            title('개별 동작 주기와 평균');
            legend('개별 주기', '평균', 'Location', 'best');
            grid on;
            hold off;
            
            % 2. Shaded Error Bar
            subplot(2, 2, 2);
            hold on;
            % 평균 ± 표준편차 영역
            upperBound = obj.statistics.mean + obj.statistics.std;
            lowerBound = obj.statistics.mean - obj.statistics.std;
            fill([timeNormalized, fliplr(timeNormalized)], ...
                 [upperBound, fliplr(lowerBound)], ...
                 'r', 'FaceAlpha', 0.3, 'EdgeColor', 'none');
            plot(timeNormalized, obj.statistics.mean, 'r-', 'LineWidth', 2);
            xlabel('정규화된 동작 주기 (%)');
            ylabel('sEMG 진폭 (μV)');
            title('Shaded Error Bar');
            legend('평균 ± 표준편차', '평균', 'Location', 'best');
            grid on;
            hold off;
            
            % 3. Envelope
            subplot(2, 2, 3);
            hold on;
            % Envelope 영역
            fill([timeNormalized, fliplr(timeNormalized)], ...
                 [obj.statistics.envelopeUpper, fliplr(obj.statistics.envelopeLower)], ...
                 'g', 'FaceAlpha', 0.4, 'EdgeColor', 'none');
            plot(timeNormalized, obj.statistics.mean, 'r-', 'LineWidth', 2);
            plot(timeNormalized, obj.statistics.max, 'g--', 'LineWidth', 1);
            plot(timeNormalized, obj.statistics.min, 'b--', 'LineWidth', 1);
            xlabel('정규화된 동작 주기 (%)');
            ylabel('sEMG 진폭 (μV)');
            title('Envelope와 극값');
            legend('Envelope (Min-Max)', '평균', '최대값', '최소값', 'Location', 'best');
            grid on;
            hold off;
            
            % 4. 박스플롯
            subplot(2, 2, 4);
            nPoints = length(obj.statistics.mean);
            quartileIndices = round([1, nPoints/4, nPoints/2, 3*nPoints/4, nPoints]);
            quartileLabels = {'0%', '25%', '50%', '75%', '100%'};
            
            boxData = zeros(size(obj.statistics.individualCycles, 1), 5);
            for i = 1:5
                boxData(:, i) = obj.statistics.individualCycles(:, quartileIndices(i));
            end
            
            boxplot(boxData, 'Labels', quartileLabels);
            xlabel('동작 주기 구간');
            ylabel('sEMG 진폭 (μV)');
            title('주요 시점별 분포');
            grid on;
            
            % 전체 제목
            sgtitle('척추기립근 sEMG 신호 분석 결과', 'FontSize', 16, 'FontWeight', 'bold');
            
            % 저장
            if ~isempty(savePath)
                saveas(gcf, savePath);
                fprintf('그래프를 %s에 저장했습니다.\n', savePath);
            end
        end
        
        function exportStatistics(obj, filename)
            % 통계값을 CSV 파일로 내보내기
            % Input: filename - 저장할 파일명
            
            if isempty(obj.statistics)
                error('먼저 통계값을 계산해주세요.');
            end
            
            if nargin < 2
                filename = 'semg_statistics.csv';
            end
            
            % 시간축 생성
            timePercent = linspace(0, 100, length(obj.statistics.mean))';
            
            % 데이터 테이블 생성
            dataTable = table(timePercent, ...
                            obj.statistics.mean', ...
                            obj.statistics.std', ...
                            obj.statistics.min', ...
                            obj.statistics.max', ...
                            obj.statistics.median', ...
                            obj.statistics.q25', ...
                            obj.statistics.q75', ...
                            'VariableNames', {'Time_Percent', 'Mean', 'Std', 'Min', 'Max', 'Median', 'Q25', 'Q75'});
            
            % 개별 주기 데이터 추가
            for i = 1:size(obj.statistics.individualCycles, 1)
                cycleVarName = sprintf('Cycle_%d', i);
                dataTable.(cycleVarName) = obj.statistics.individualCycles(i, :)';
            end
            
            % CSV 파일로 저장
            writetable(dataTable, filename);
            fprintf('통계값을 %s에 저장했습니다.\n', filename);
        end
        
        function printSummary(obj)
            % 분석 결과 요약 출력
            
            if isempty(obj.statistics)
                error('먼저 통계값을 계산해주세요.');
            end
            
            fprintf('\n=== 척추기립근 sEMG 분석 결과 요약 ===\n');
            fprintf('총 데이터 길이: %d 샘플\n', length(obj.rawData));
            fprintf('분할된 동작 주기: %d개\n', length(obj.segmentedData));
            fprintf('정규화된 세그먼트 길이: %d 샘플\n', length(obj.statistics.mean));
            fprintf('전체 평균 진폭: %.2f μV\n', mean(obj.statistics.mean));
            fprintf('최대 진폭: %.2f μV\n', max(obj.statistics.max));
            fprintf('최소 진폭: %.2f μV\n', min(obj.statistics.min));
            fprintf('평균 표준편차: %.2f μV\n', mean(obj.statistics.std));
            
            fprintf('\n동작 주기별 특성:\n');
            for i = 1:size(obj.statistics.individualCycles, 1)
                cycleMean = mean(obj.statistics.individualCycles(i, :));
                cycleMax = max(obj.statistics.individualCycles(i, :));
                fprintf('  주기 %2d: 평균 %6.2f μV, 최대 %6.2f μV\n', i, cycleMean, cycleMax);
            end
        end
    end
end