#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
척추기립근 sEMG 데이터 분석 - 간단한 사용 예제

실제 데이터 파일을 로드하여 분석하는 예제입니다.
"""

import numpy as np
import pandas as pd
from semg_analysis import sEMGAnalyzer

def analyze_real_data(data_file, sampling_rate=1000, num_cycles=10):
    """
    실제 sEMG 데이터 파일을 분석하는 함수
    
    Parameters:
    data_file (str): 데이터 파일 경로 (.csv, .txt, .npy 등)
    sampling_rate (int): 샘플링 주파수
    num_cycles (int): 반복 동작 횟수
    
    Returns:
    analyzer: 분석 결과가 포함된 sEMGAnalyzer 객체
    """
    
    # 1. 분석기 초기화
    analyzer = sEMGAnalyzer(sampling_rate=sampling_rate)
    
    # 2. 데이터 로드
    try:
        if data_file.endswith('.csv'):
            # CSV 파일인 경우
            df = pd.read_csv(data_file)
            # 첫 번째 열이 sEMG 데이터라고 가정
            data = df.iloc[:, 0].values
        elif data_file.endswith('.txt'):
            # 텍스트 파일인 경우
            data = np.loadtxt(data_file)
        elif data_file.endswith('.npy'):
            # NumPy 바이너리 파일인 경우
            data = np.load(data_file)
        else:
            # 기본적으로 텍스트 파일로 시도
            data = np.loadtxt(data_file)
            
        analyzer.load_data(data)
        
    except Exception as e:
        print(f"데이터 로드 중 오류 발생: {e}")
        print("지원되는 파일 형식: .csv, .txt, .npy")
        return None
    
    # 3. 신호 전처리
    print("신호 전처리 중...")
    analyzer.preprocess_data(
        highpass_freq=20,    # 고역통과 필터: 20Hz
        lowpass_freq=450,    # 저역통과 필터: 450Hz
        notch_freq=60        # 노치 필터: 60Hz (전원 잡음)
    )
    
    # 4. 동작 주기별 분할
    print(f"{num_cycles}개 동작 주기로 분할 중...")
    segments, rms_signal = analyzer.segment_data(
        num_cycles=num_cycles, 
        method='threshold'  # 또는 'peak' 사용 가능
    )
    
    # 5. 세그먼트 길이 정규화
    print("세그먼트 길이 정규화 중...")
    analyzer.normalize_segments()
    
    # 6. 통계값 계산
    print("통계값 계산 중...")
    stats = analyzer.calculate_statistics()
    
    # 7. 결과 시각화
    print("결과 시각화 중...")
    analyzer.plot_results(save_path=f'{data_file}_analysis_results.png')
    
    # 8. 통계값 저장
    print("통계값 저장 중...")
    df_stats = analyzer.export_statistics(f'{data_file}_statistics.csv')
    
    # 9. 주요 결과 출력
    print("\n" + "="*50)
    print("분석 결과 요약")
    print("="*50)
    print(f"총 데이터 길이: {len(analyzer.raw_data)} 샘플")
    print(f"분할된 동작 주기: {len(analyzer.segmented_data)}개")
    print(f"정규화된 세그먼트 길이: {len(analyzer.statistics['mean'])} 샘플")
    print(f"전체 평균 진폭: {np.mean(analyzer.statistics['mean']):.2f} μV")
    print(f"최대 진폭: {np.max(analyzer.statistics['max']):.2f} μV")
    print(f"최소 진폭: {np.min(analyzer.statistics['min']):.2f} μV")
    print(f"평균 표준편차: {np.mean(analyzer.statistics['std']):.2f} μV")
    
    # 동작 주기별 특성 분석
    print("\n동작 주기별 특성:")
    for i, cycle in enumerate(analyzer.statistics['individual_cycles']):
        cycle_mean = np.mean(cycle)
        cycle_max = np.max(cycle)
        print(f"  주기 {i+1}: 평균 {cycle_mean:.2f} μV, 최대 {cycle_max:.2f} μV")
    
    return analyzer

def create_sample_data(filename='sample_semg_data.csv'):
    """
    테스트용 샘플 데이터 생성
    
    Parameters:
    filename (str): 저장할 파일명
    """
    print(f"샘플 데이터 생성 중: {filename}")
    
    # 60초, 1000Hz 샘플링
    t = np.linspace(0, 60, 60000)
    sample_data = np.zeros_like(t)
    
    # 10회 반복 동작 시뮬레이션
    for i in range(10):
        start_time = i * 6  # 6초마다 동작
        cycle_t = np.linspace(0, 2*np.pi, 2000)  # 2초 동작
        
        # 허리굽힘 동작을 모사한 신호 (지수 감쇠하는 사인파)
        cycle_signal = 100 * np.sin(cycle_t) * np.exp(-cycle_t/4) + 50
        
        # 개별 동작마다 약간의 변동성 추가
        variation = np.random.normal(1, 0.1)  # 10% 변동
        cycle_signal *= variation
        
        start_idx = int(start_time * 1000)
        end_idx = start_idx + len(cycle_signal)
        if end_idx <= len(sample_data):
            sample_data[start_idx:end_idx] += cycle_signal
    
    # 베이스라인 노이즈 추가
    baseline_noise = np.random.normal(0, 5, len(sample_data))
    sample_data += baseline_noise
    
    # 60Hz 전원 잡음 추가
    power_noise = 3 * np.sin(2 * np.pi * 60 * t)
    sample_data += power_noise
    
    # CSV 파일로 저장
    df = pd.DataFrame({
        'Time_s': t,
        'sEMG_uV': sample_data
    })
    df.to_csv(filename, index=False)
    print(f"샘플 데이터 저장 완료: {filename}")
    
    return filename

if __name__ == "__main__":
    # 사용 방법 1: 샘플 데이터로 테스트
    print("=== 샘플 데이터로 테스트 ===")
    sample_file = create_sample_data('sample_semg_data.csv')
    analyzer = analyze_real_data(sample_file, sampling_rate=1000, num_cycles=10)
    
    # 사용 방법 2: 실제 데이터 파일 분석
    # (실제 파일이 있을 때 주석 해제하여 사용)
    """
    print("\n=== 실제 데이터 분석 ===")
    real_data_file = "your_semg_data.csv"  # 실제 파일 경로로 변경
    analyzer = analyze_real_data(real_data_file, sampling_rate=1000, num_cycles=10)
    """
    
    print("\n분석 완료!")
    print("생성된 파일:")
    print("- sample_semg_data.csv_analysis_results.png (시각화 결과)")
    print("- sample_semg_data.csv_statistics.csv (통계값)")