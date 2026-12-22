All records are simulated. No real drugs, institutions or patients are involved.  
Does current use of Drug A change the hazard of a first adverse event X?  
The adjusted time-varying Cox model estimated an HR of 1.52 against a true HR of 1.50.

# 약물 A 복용 중 이상반응 X의 발생 위험은 어떻게 달라질까?

**모든 자료는 모의 생성이며 실제 약, 기관, 환자와 무관하다.** 복용 중에만 X의 순간위험이 미복용 때의 1.50배가 되도록 설정했다. 등록자 10,000명 중 9,840명을 분석했고 첫 X는 3,700명에게서 관찰됐다.

| 노출 정의와 보정 | HR (95% 신뢰구간) | 반복실험 평균 HR | 로그 HR 편향 | 95% 신뢰구간 포함률 |
|---|---:|---:|---:|---:|
| 처방 경험을 등록일부터 고정, 보정 | 0.37 (0.35, 0.40) | 0.3661 | -1.4169 | 0% |
| 현재 복용, 미보정 | 1.95 (1.82, 2.10) | 1.9403 | 0.2514 | 42% |
| 현재 복용, 보정 | 1.52 (1.41, 1.63) | 1.5086 | -0.0006 | 96.5% |

[단일 코호트 추정치](output/models.csv)와 [1,000명씩 200회 반복한 결과](output/simulation.csv)다. 포함률은 각 반복의 신뢰구간 안에 참값이 들어간 비율이다.

![세 Cox 모형의 위험비와 신뢰구간. 점선은 참값, 실선은 차이가 없는 지점이다.](output/forest.png)

**왜 고정 모형에서는 방향까지 바뀔까?** 첫 X가 발생하면 추적이 끝난다. 따라서 처방을 받은 사람은 첫 처방까지 X가 없었던 사람이다. 고정 모형은 그 대기 시간까지 복용 시간으로 세어 위험을 낮게 추정한다(불멸시간 편향). 처방 시작과 종료에 맞춰 시간을 나누면 대기 시간은 미복용에 들어간다.

시간을 나눠도 교란은 남는다. [처방 경험군의 평균 나이](output/baseline.csv)는 59.77세로 비경험군 53.81세보다 많았다. 보정 모형에는 나이, 성별, 기저질환, 로그 크레아티닌을 넣었다. [비례위험 검정](output/ph.csv)에서 고정 모형의 노출 항은 뚜렷한 위반을 보였다. 보정 시간가변 모형에서는 노출 항과 전체 검정에서 뚜렷한 신호가 없었지만 성별 항은 경계 수준이었다.

## 오류를 어떻게 처리했나?

[주입 수와 검출 수](output/quality.csv)는 각 규칙에서 일치했다. 완전 중복 처방 100건, 등록 전 처방 80건, 사망 후 진단 60건을 제거했다. mg/dL로 잘못 표기한 크레아티닌 120건은 단위를 환산했다. [출생연도가 불가능한 70명과 성별이 없는 90명](output/flow.csv)은 제외했다.

[민감도 분석](output/sensitivity.csv)에서 처방 종료 뒤 14일과 30일까지 복용으로 보면 보정 HR은 각각 1.477과 1.462였다. 정제 전에는 1.531이었다. 정제 전후에는 분석 대상도 달라지므로 이 차이를 특정 오류의 영향으로 해석할 수 없다. 실제 복약 여부나 추적 중 변하는 교란요인은 모의하지 않았다.

## 실행

R과 `survival`, `ggplot2`, `testthat`이 설치된 환경에서 저장소 최상위 폴더를 연다.

```sh
Rscript run_all.R
Rscript tests/test_cohort.R
```

`data/`에 모의 원자료가 생성되고 `output/`에 [발생률](output/incidence.csv), [반복실험 분포](output/distribution.png), [오류 대조 그림](output/quality.png) 등이 저장된다. 세부 정의는 [분석 계획](docs/SAP.md)과 [데이터 사전](docs/data_dictionary.md)에 있다.
