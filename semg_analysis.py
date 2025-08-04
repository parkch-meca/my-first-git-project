import numpy as np
import matplotlib.pyplot as plt
import pandas as pd
from scipy import signal
from scipy.signal import find_peaks
import seaborn as sns

class sEMGAnalyzer:
    def __init__(self, sampling_rate=1000):
        """
        sEMG 데이터 분석기 초기화
        
        Parameters:
        sampling_rate (int): 샘플링 주파수 (Hz)
        """
        self.sampling_rate = sampling_rate
        self.raw_data = None
        self.filtered_data = None
        self.segmented_data = []
        self.statistics = {}
        
    def load_data(self, data):
        """
        데이터 로드 (numpy array, pandas Series, 또는 리스트)
        
        Parameters:
        data: sEMG 신호 데이터
        """
        self.raw_data = np.array(data)
        print(f"데이터 로드 완료: {len(self.raw_data)} 샘플")
        
    def preprocess_data(self, highpass_freq=20, lowpass_freq=450, notch_freq=60):
        """
        sEMG 신호 전처리 (필터링)
        
        Parameters:
        highpass_freq (float): 고역통과 필터 차단주파수
        lowpass_freq (float): 저역통과 필터 차단주파수  
        notch_freq (float): 노치 필터 주파수 (전원 잡음 제거)
        """
        if self.raw_data is None:
            raise ValueError("데이터를 먼저 로드해주세요.")
            
        # 고역통과 필터 (저주파 잡음 제거)
        sos_high = signal.butter(4, highpass_freq, btype='high', 
                                fs=self.sampling_rate, output='sos')
        filtered_signal = signal.sosfilt(sos_high, self.raw_data)
        
        # 저역통과 필터 (고주파 잡음 제거)
        sos_low = signal.butter(4, lowpass_freq, btype='low', 
                               fs=self.sampling_rate, output='sos')
        filtered_signal = signal.sosfilt(sos_low, filtered_signal)
        
        # 노치 필터 (60Hz 전원 잡음 제거)
        b_notch, a_notch = signal.iirnotch(notch_freq, 30, fs=self.sampling_rate)
        self.filtered_data = signal.filtfilt(b_notch, a_notch, filtered_signal)
        
        print("신호 전처리 완료")
        
    def detect_movement_cycles(self, method='threshold', threshold_percentile=10, 
                             min_distance=None, prominence=None):
        """
        반복 동작 주기 검출
        
        Parameters:
        method (str): 검출 방법 ('threshold', 'peak', 'manual')
        threshold_percentile (float): 임계값 백분위수
        min_distance (int): 피크 간 최소 거리
        prominence (float): 피크 prominence
        """
        if self.filtered_data is None:
            raise ValueError("데이터를 먼저 전처리해주세요.")
            
        # RMS 신호 계산 (윈도우 크기: 100ms)
        window_size = int(0.1 * self.sampling_rate)
        rms_signal = np.sqrt(np.convolve(self.filtered_data**2, 
                                       np.ones(window_size)/window_size, mode='same'))
        
        if method == 'threshold':
            # 임계값 기반 검출
            threshold = np.percentile(rms_signal, threshold_percentile)
            
            # 임계값을 넘는 구간 찾기
            above_threshold = rms_signal > threshold
            diff = np.diff(above_threshold.astype(int))
            
            # 동작 시작점과 끝점 찾기
            starts = np.where(diff == 1)[0] + 1
            ends = np.where(diff == -1)[0] + 1
            
            # 첫 번째와 마지막 구간 처리
            if above_threshold[0]:
                starts = np.concatenate([[0], starts])
            if above_threshold[-1]:
                ends = np.concatenate([ends, [len(above_threshold)]])
                
        elif method == 'peak':
            # 피크 기반 검출
            if min_distance is None:
                min_distance = int(2 * self.sampling_rate)  # 2초 최소 간격
            if prominence is None:
                prominence = np.std(rms_signal) * 0.5
                
            peaks, _ = find_peaks(rms_signal, distance=min_distance, prominence=prominence)
            
            # 피크 기준으로 동작 구간 분할
            if len(peaks) > 1:
                mid_points = [(peaks[i] + peaks[i+1]) // 2 for i in range(len(peaks)-1)]
                starts = [0] + mid_points
                ends = mid_points + [len(self.filtered_data)]
            else:
                starts = [0]
                ends = [len(self.filtered_data)]
                
        return starts, ends, rms_signal
        
    def segment_data(self, num_cycles=10, method='threshold'):
        """
        데이터를 동작 주기별로 분할
        
        Parameters:
        num_cycles (int): 예상 반복 횟수
        method (str): 분할 방법
        """
        starts, ends, rms_signal = self.detect_movement_cycles(method=method)
        
        # 가장 긴 구간들을 선택 (실제 동작 구간일 가능성이 높음)
        durations = [end - start for start, end in zip(starts, ends)]
        
        if len(durations) >= num_cycles:
            # 가장 긴 구간들을 선택
            sorted_indices = np.argsort(durations)[-num_cycles:]
            selected_segments = [(starts[i], ends[i]) for i in sorted_indices]
            selected_segments.sort()  # 시간 순으로 정렬
        else:
            # 전체 데이터를 균등하게 분할
            total_length = len(self.filtered_data)
            segment_length = total_length // num_cycles
            selected_segments = [(i * segment_length, (i + 1) * segment_length) 
                               for i in range(num_cycles)]
            
        # 데이터 분할
        self.segmented_data = []
        for start, end in selected_segments:
            segment = self.filtered_data[start:end]
            self.segmented_data.append(segment)
            
        print(f"{len(self.segmented_data)}개 동작 주기로 분할 완료")
        return selected_segments, rms_signal
        
    def normalize_segments(self, target_length=None):
        """
        분할된 데이터를 동일한 길이로 정규화
        
        Parameters:
        target_length (int): 목표 길이 (None이면 평균 길이 사용)
        """
        if not self.segmented_data:
            raise ValueError("먼저 데이터를 분할해주세요.")
            
        if target_length is None:
            target_length = int(np.mean([len(seg) for seg in self.segmented_data]))
            
        normalized_segments = []
        for segment in self.segmented_data:
            # 선형 보간을 사용하여 길이 정규화
            original_indices = np.linspace(0, len(segment)-1, len(segment))
            target_indices = np.linspace(0, len(segment)-1, target_length)
            normalized_segment = np.interp(target_indices, original_indices, segment)
            normalized_segments.append(normalized_segment)
            
        self.segmented_data = normalized_segments
        print(f"모든 세그먼트를 {target_length} 샘플로 정규화 완료")
        
    def calculate_statistics(self):
        """
        통계값 계산 (평균, 표준편차, 최소값, 최대값, envelope)
        """
        if not self.segmented_data:
            raise ValueError("먼저 데이터를 분할해주세요.")
            
        # 2D 배열로 변환
        data_matrix = np.array(self.segmented_data)
        
        # 통계값 계산
        self.statistics = {
            'mean': np.mean(data_matrix, axis=0),
            'std': np.std(data_matrix, axis=0),
            'min': np.min(data_matrix, axis=0),
            'max': np.max(data_matrix, axis=0),
            'median': np.median(data_matrix, axis=0),
            'q25': np.percentile(data_matrix, 25, axis=0),
            'q75': np.percentile(data_matrix, 75, axis=0),
            'envelope_upper': np.max(data_matrix, axis=0),
            'envelope_lower': np.min(data_matrix, axis=0),
            'individual_cycles': data_matrix
        }
        
        print("통계값 계산 완료")
        return self.statistics
        
    def plot_results(self, figsize=(15, 12), save_path=None):
        """
        결과 시각화
        
        Parameters:
        figsize (tuple): 그림 크기
        save_path (str): 저장 경로 (None이면 저장 안함)
        """
        if not self.statistics:
            raise ValueError("먼저 통계값을 계산해주세요.")
            
        fig, axes = plt.subplots(2, 2, figsize=figsize)
        fig.suptitle('척추기립근 sEMG 신호 분석 결과', fontsize=16, fontweight='bold')
        
        # 시간축 생성 (정규화된 주기: 0-100%)
        time_normalized = np.linspace(0, 100, len(self.statistics['mean']))
        
        # 1. 개별 주기와 평균
        ax1 = axes[0, 0]
        for i, cycle in enumerate(self.statistics['individual_cycles']):
            ax1.plot(time_normalized, cycle, alpha=0.3, color='lightblue', 
                    linewidth=0.8, label='개별 주기' if i == 0 else "")
        ax1.plot(time_normalized, self.statistics['mean'], 'r-', linewidth=2, 
                label='평균')
        ax1.set_xlabel('정규화된 동작 주기 (%)')
        ax1.set_ylabel('sEMG 진폭 (μV)')
        ax1.set_title('개별 동작 주기와 평균')
        ax1.legend()
        ax1.grid(True, alpha=0.3)
        
        # 2. Shaded Error Bar (평균 ± 표준편차)
        ax2 = axes[0, 1]
        ax2.plot(time_normalized, self.statistics['mean'], 'r-', linewidth=2, 
                label='평균')
        ax2.fill_between(time_normalized, 
                        self.statistics['mean'] - self.statistics['std'],
                        self.statistics['mean'] + self.statistics['std'],
                        alpha=0.3, color='red', label='평균 ± 표준편차')
        ax2.set_xlabel('정규화된 동작 주기 (%)')
        ax2.set_ylabel('sEMG 진폭 (μV)')
        ax2.set_title('Shaded Error Bar')
        ax2.legend()
        ax2.grid(True, alpha=0.3)
        
        # 3. Envelope (최대-최소 범위)
        ax3 = axes[1, 0]
        ax3.fill_between(time_normalized, 
                        self.statistics['envelope_lower'],
                        self.statistics['envelope_upper'],
                        alpha=0.4, color='green', label='Envelope (Min-Max)')
        ax3.plot(time_normalized, self.statistics['mean'], 'r-', linewidth=2, 
                label='평균')
        ax3.plot(time_normalized, self.statistics['max'], 'g--', linewidth=1, 
                label='최대값')
        ax3.plot(time_normalized, self.statistics['min'], 'b--', linewidth=1, 
                label='최소값')
        ax3.set_xlabel('정규화된 동작 주기 (%)')
        ax3.set_ylabel('sEMG 진폭 (μV)')
        ax3.set_title('Envelope와 극값')
        ax3.legend()
        ax3.grid(True, alpha=0.3)
        
        # 4. 박스플롯 (주요 시점에서의 분포)
        ax4 = axes[1, 1]
        # 주기를 4구간으로 나누어 박스플롯 생성
        n_points = len(self.statistics['mean'])
        quartile_indices = [0, n_points//4, n_points//2, 3*n_points//4, n_points-1]
        quartile_labels = ['0%', '25%', '50%', '75%', '100%']
        
        box_data = []
        for idx in quartile_indices:
            box_data.append(self.statistics['individual_cycles'][:, idx])
            
        bp = ax4.boxplot(box_data, labels=quartile_labels, patch_artist=True)
        for patch in bp['boxes']:
            patch.set_facecolor('lightblue')
        ax4.set_xlabel('동작 주기 구간')
        ax4.set_ylabel('sEMG 진폭 (μV)')
        ax4.set_title('주요 시점별 분포')
        ax4.grid(True, alpha=0.3)
        
        plt.tight_layout()
        
        if save_path:
            plt.savefig(save_path, dpi=300, bbox_inches='tight')
            print(f"그래프를 {save_path}에 저장했습니다.")
            
        plt.show()
        
    def export_statistics(self, filename='semg_statistics.csv'):
        """
        통계값을 CSV 파일로 내보내기
        
        Parameters:
        filename (str): 저장할 파일명
        """
        if not self.statistics:
            raise ValueError("먼저 통계값을 계산해주세요.")
            
        # DataFrame 생성
        time_normalized = np.linspace(0, 100, len(self.statistics['mean']))
        
        df = pd.DataFrame({
            'Time_Percent': time_normalized,
            'Mean': self.statistics['mean'],
            'Std': self.statistics['std'],
            'Min': self.statistics['min'],
            'Max': self.statistics['max'],
            'Median': self.statistics['median'],
            'Q25': self.statistics['q25'],
            'Q75': self.statistics['q75']
        })
        
        # 개별 주기 데이터 추가
        for i, cycle in enumerate(self.statistics['individual_cycles']):
            df[f'Cycle_{i+1}'] = cycle
            
        df.to_csv(filename, index=False)
        print(f"통계값을 {filename}에 저장했습니다.")
        
        return df

# 사용 예제
def example_usage():
    """
    사용 예제 함수
    """
    # 1. 분석기 초기화
    analyzer = sEMGAnalyzer(sampling_rate=1000)
    
    # 2. 샘플 데이터 생성 (실제로는 파일에서 로드)
    # 10회 반복 동작을 시뮬레이션한 sEMG 신호
    t = np.linspace(0, 60, 60000)  # 60초, 1000Hz
    sample_data = np.zeros_like(t)
    
    # 10회 반복 동작 시뮬레이션
    for i in range(10):
        start_time = i * 6  # 6초마다 동작
        cycle_t = np.linspace(0, 2*np.pi, 2000)  # 2초 동작
        cycle_signal = 100 * np.sin(cycle_t) * np.exp(-cycle_t/4) + 50
        
        start_idx = int(start_time * 1000)
        end_idx = start_idx + len(cycle_signal)
        if end_idx <= len(sample_data):
            sample_data[start_idx:end_idx] += cycle_signal
    
    # 노이즈 추가
    sample_data += np.random.normal(0, 10, len(sample_data))
    
    # 3. 데이터 로드 및 분석
    analyzer.load_data(sample_data)
    analyzer.preprocess_data()
    analyzer.segment_data(num_cycles=10, method='threshold')
    analyzer.normalize_segments()
    analyzer.calculate_statistics()
    
    # 4. 결과 시각화
    analyzer.plot_results(save_path='semg_analysis_results.png')
    
    # 5. 통계값 내보내기
    df_stats = analyzer.export_statistics('semg_statistics.csv')
    
    return analyzer, df_stats

if __name__ == "__main__":
    # 예제 실행
    analyzer, stats_df = example_usage()
    
    # 주요 통계값 출력
    print("\n=== 주요 통계값 ===")
    print(f"전체 평균값: {np.mean(analyzer.statistics['mean']):.2f} μV")
    print(f"최대 평균값: {np.max(analyzer.statistics['mean']):.2f} μV")
    print(f"최소 평균값: {np.min(analyzer.statistics['mean']):.2f} μV")
    print(f"평균 표준편차: {np.mean(analyzer.statistics['std']):.2f} μV")