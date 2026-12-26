"""Rebuild Medicare audit watchlist from a CLEAN claims snapshot.
Usage: python audit_watchlist.py claims_clean.csv --output-dir audit_outputs
Dependencies: pandas, numpy, matplotlib. All patient identifiers stay local.
Use the complete accumulated history, not an isolated week, for readmissions.
"""
import argparse
from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

FLAGS = [f"F{i}" for i in range(1,7)]
AMOUNT = "InscClaimAmtReimbursed"
PHY = ["AttendingPhysician","OperatingPhysician","OtherPhysician"]
REQ = ["Provider","ClaimID","BeneID","ClaimType","ClaimStartDt","AdmissionDt","DischargeDt",AMOUNT,"State"]+PHY
RULES = """F1: at least one OP claim strictly inside a valid IP stay for the same beneficiary.
F2: at least one IP admission before that beneficiary's immediately preceding IP discharge (order by AdmissionDt, ClaimID).
F3: at least one claim with exactly zero reimbursement.
F4: mean IP reimbursement > twice the median of provider-level IP means.
F5: >=20 IP admissions and 30-day readmission rate > twice the portfolio rate; readmission is 0-30 days after immediately previous IP discharge across providers; denominator all IP admissions.
F6: an attending physician appears under >=3 distinct providers.
Risk score = count of flags present, not anomaly count or evidence of wrongdoing."""
EXAMPLES = """Worked examples (fictional, unrelated to actual providers):
EXAMPLE-H: score 3; F1=1 (2 OP claims), F2=1 (1 overlap), F3=1 (4 zero payments); 100 claims; $80,000 total. Priority: High. Evidence: F1=2, F2=1, F3=4 claims. Possible explanations: separately payable services, transfer or date correction, denied/adjusted payments. Request itemized bills, stay records, remittance advice. No fraud conclusion.
EXAMPLE-L: score 0; F1-F6=0; 40 claims; $10,000 total. Priority: Low. Evidence: no rule triggered; no proof of compliance. Possible explanations: no observed threshold breach. Request routine sample and coding/payment reconciliation if selected."""
FORMAT = """For each row, return: Provider | Priority (Low=0, Medium=1-2, High=3-6) | Total reimbursement | Risk score | Flags + observed counts/rates/thresholds | Possible innocent explanations (hypotheses only) | Records to request.
Use only supplied numbers; if unavailable write 'not provided'. Do not estimate suspicious dollar amounts, assume intent, or call providers fraudulent. These are screening flags and total provider spend is not identified loss. No patient-level data or dates of birth. Use the requested order; review and validate every number."""
def load_claims(path):
    c = pd.read_csv(path, usecols=REQ, dtype={k:"string" for k in REQ if k!=AMOUNT},
                    na_values=["NA","N/A","NULL","null"], low_memory=False)
    for k in REQ:
        if k!=AMOUNT:
            c[k] = c[k].str.strip().replace("",pd.NA)
    if c.empty: raise ValueError("No claims found.")
    if c[["Provider","ClaimID","BeneID","ClaimType"]].isna().any().any() or c.ClaimID.duplicated().any():
        raise ValueError("Missing keys or duplicate ClaimID; reconcile input first.")
    if not c.ClaimType.isin(["IP","OP"]).all():
        raise ValueError("Expected ClaimType IP or OP.")
    c[AMOUNT]=pd.to_numeric(c[AMOUNT],errors="coerce")
    if c[AMOUNT].isna().any() or not np.isfinite(c[AMOUNT]).all():
        raise ValueError("Invalid reimbursement.")
    for k in ["ClaimStartDt","AdmissionDt","DischargeDt"]:
        c[k]=pd.to_datetime(c[k],errors="coerce")
    if c.ClaimStartDt.isna().any(): raise ValueError("Invalid claim start date.")
    ip=c.ClaimType.eq("IP")
    if c.loc[ip,["AdmissionDt","DischargeDt"]].isna().any().any() or c.loc[ip,"DischargeDt"].lt(c.loc[ip,"AdmissionDt"]).any():
        raise ValueError("Invalid inpatient dates; reconcile before scoring.")
    return c

def summarize(c):
    c=c.copy()
    ip=c.ClaimType.eq("IP")
    hist=c.loc[ip,["BeneID","ClaimID","AdmissionDt","DischargeDt"]].sort_values(["BeneID","AdmissionDt","ClaimID"])
    hist["prior"]=hist.groupby("BeneID")["DischargeDt"].shift()
    gap=(hist.AdmissionDt-hist.prior).dt.days
    c["F2"]=c.ClaimID.isin(hist.loc[gap.lt(0),"ClaimID"]).astype(int)
    c["Readmission"]=c.ClaimID.isin(hist.loc[gap.between(0,30),"ClaimID"]).astype(int)
    # Same-patient interval join. Deduplicate by OP claim, never multiply claim spend.
    # Merge in batches to bound temporary memory on larger snapshots.
    op=c.loc[~ip,["ClaimID","BeneID","ClaimStartDt"]]
    stays=c.loc[ip,["BeneID","AdmissionDt","DischargeDt"]]
    f1=set()
    for start in range(0,len(op),25000):
        pairs=op.iloc[start:start+25000].merge(stays,on="BeneID",how="inner")
        ids=pairs.loc[pairs.ClaimStartDt.gt(pairs.AdmissionDt)&pairs.ClaimStartDt.lt(pairs.DischargeDt),"ClaimID"]
        f1.update(ids)
    c["F1"]=c.ClaimID.isin(f1).astype(int)
    c["F3"]=c[AMOUNT].eq(0).astype(int)
    c["IPSpend"]=c[AMOUNT].where(ip,0)
    c["IPAdmission"]=ip.astype(int)
    p=c.groupby("Provider",as_index=False).agg(
        claims=("ClaimID","size"),patients=("BeneID","nunique"),physicians=("AttendingPhysician","nunique"),
        total_reimbursed=(AMOUNT,"sum"),avg_reimbursed=(AMOUNT,"mean"),ip_spend=("IPSpend","sum"),
        ip_admissions=("IPAdmission","sum"),readmissions=("Readmission","sum"),
        f1_claims=("F1","sum"),f2_claims=("F2","sum"),f3_claims=("F3","sum"),
        F1=("F1","max"),F2=("F2","max"),F3=("F3","max"))
    roles=c[["Provider"]+PHY].melt(id_vars="Provider",value_name="Physician").dropna(subset=["Physician"])
    p["all_role_physicians"]=p.Provider.map(roles.groupby("Provider").Physician.nunique()).fillna(0).astype(int)
    p["ip_share"]=p.ip_spend/p.total_reimbursed.replace(0,np.nan)
    p["readmission_rate"]=p.readmissions/p.ip_admissions.replace(0,np.nan)
    p["avg_ip_claim"]=p.ip_spend/p.ip_admissions.replace(0,np.nan)
    median=float(p.avg_ip_claim.median())
    overall=c.Readmission.sum()/c.IPAdmission.sum() if c.IPAdmission.sum() else np.nan
    p["F4"]=p.avg_ip_claim.gt(2*median).astype(int)
    p["F5"]=(p.ip_admissions.ge(20)&p.readmission_rate.gt(2*overall)).astype(int)
    links=c[["Provider","AttendingPhysician"]].dropna().drop_duplicates()
    links["n_providers"]=links.groupby("AttendingPhysician").Provider.transform("nunique")
    p["max_attending_provider_links"]=p.Provider.map(links.groupby("Provider").n_providers.max()).fillna(0).astype(int)
    p["F6"]=p.max_attending_provider_links.ge(3).astype(int)
    p["risk_score"]=p[FLAGS].sum(axis=1)
    p["provider_spend_share"]=p.total_reimbursed/p.total_reimbursed.sum() if p.total_reimbursed.sum() else np.nan
    p=p.sort_values(["risk_score","total_reimbursed","Provider"],ascending=[False,False,True]).reset_index(drop=True)
    p["audit_rank"]=np.arange(1,len(p)+1)
    p["watchlist_eligible"]=p.risk_score.ge(2)
    # State means beneficiary residence, not provider billing location.
    state=c[["State","Provider","ClaimID",AMOUNT]].merge(p[["Provider","risk_score"]+FLAGS],on="Provider",validate="many_to_one")
    state["eligible_provider"]=state.Provider.where(state.risk_score.ge(2))
    state["eligible_spend"]=state[AMOUNT].where(state.risk_score.ge(2),0)
    state["eligible_claim"]=state.risk_score.ge(2).astype(int)
    # Count distinct providers triggering each flag within each beneficiary-state slice.
    # Providers with claims across states appear more than once; do not sum state counts.
    flag_state=state[["State","Provider"]+FLAGS].drop_duplicates()
    for f in FLAGS:
        flag_state[f]=flag_state[f].astype(int)
    by_state_flags=flag_state.groupby("State",dropna=False)[FLAGS].sum().add_suffix("_providers").reset_index()
    state=state.groupby("State",dropna=False).agg(claims=("ClaimID","size"),reimbursed=(AMOUNT,"sum"),
     distinct_providers=("Provider","nunique"),eligible_providers=("eligible_provider","nunique"),
     eligible_claims=("eligible_claim","sum"),eligible_spend=("eligible_spend","sum")).reset_index()
    state=state.merge(by_state_flags,on="State",how="left",validate="one_to_one")
    assert int(p.claims.sum())==len(c) and np.isclose(p.total_reimbursed.sum(),c[AMOUNT].sum())
    assert p.risk_score.between(0,6).all()
    return p,state,median,overall

def make_prompt(rows,median,overall,median_all):
    safe_cols=["Provider","claims","patients","total_reimbursed","avg_reimbursed","ip_admissions",
     "readmissions","readmission_rate","avg_ip_claim","f1_claims","f2_claims","f3_claims",
     "max_attending_provider_links"]+FLAGS+["risk_score"]
    payload=rows[safe_cols].copy()
    # Rate as percentage in input, no ambiguity.
    payload["readmission_rate_pct"]=payload.pop("readmission_rate")*100
    return ("You are a Medicare claims audit analyst. Write a neutral evidence-based audit brief for each provider.\n"+
            RULES+f"\nBenchmarks: median provider average all-claim reimbursement ${median_all:,.2f}; "
            f"median provider average IP claim ${median:,.2f}; F4 threshold ${2*median:,.2f}; "
            f"overall 30-day readmission rate {overall:.4%}; F5 threshold {2*overall:.4%}.\n"+
            EXAMPLES+"\n"+FORMAT+"\nProvider-level CSV (blank=no applicable value):\n"+
            payload.to_csv(index=False,float_format="%.6f",na_rep=""))

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("claims_file",nargs="?",default="claims_clean.csv")
    parser.add_argument("--output-dir",default=".")
    args=parser.parse_args()
    source=Path(args.claims_file); out=Path(args.output_dir); out.mkdir(parents=True,exist_ok=True)
    c=load_claims(source); p,state,median,overall=summarize(c)
    p.to_csv(out/"audit_watchlist.csv",index=False)
    eligible=p[p.watchlist_eligible]
    counts=p[FLAGS].sum()
    summary=["MEDICARE CLAIMS | WEEKLY AUDIT SCREEN (snapshot, not a fraud finding)",f"Input: {source.name}",
             f"Claims: {len(c):,} | Providers: {len(p):,} | Reimbursed: ${p.total_reimbursed.sum():,.2f}",
             f"Risk >=2: {len(eligible):,} providers | Total reimbursement to eligible providers: ${eligible.total_reimbursed.sum():,.2f} (not identified loss)",
             f"IP admissions: {p.ip_admissions.sum():,} | Readmissions: {p.readmissions.sum():,} | Overall rate: {overall:.4%}",
             f"Median provider IP mean: ${median:,.2f}", "Flag totals (distinct providers; categories overlap):"]
    for f in FLAGS:
        summary.append(f"{f}: {int(counts[f]):,} providers; total provider spend ${p.loc[p[f].eq(1),'total_reimbursed'].sum():,.2f}")
    summary += ["\nRisk score distribution:",p.risk_score.value_counts().sort_index().to_string(),
                "\nBy beneficiary state code (not provider location; distinct providers overlap across states):",
                state.to_string(index=False), "\n--- READY-TO-PASTE PROVIDER-LEVEL PROMPT ---",
                make_prompt(eligible.head(10),median,overall,p.avg_reimbursed.median())]
    (out/"audit_summary.txt").write_text("\n".join(summary),encoding="utf-8")
    fig,ax=plt.subplots(figsize=(8,4.5)); bars=ax.bar(FLAGS,counts.to_numpy(),color=["#116B88","#116B88","#DA8A2A","#116B88","#116B88","#116B88"])
    ax.bar_label(bars,padding=4,fmt="%d",fontsize=11); ax.set_ylim(0,max(1,counts.max())*1.17)
    ax.set_title("Providers triggering each audit rule",loc="left",fontweight="bold",fontsize=15)
    ax.set_ylabel("Distinct providers"); ax.set_xlabel("Rule (providers may trigger several)")
    ax.spines[["top","right"]].set_visible(False); ax.grid(axis="y",linewidth=.5,alpha=.3); ax.set_axisbelow(True)
    fig.tight_layout(); fig.savefig(out/"flags_by_type.png",dpi=180); plt.close(fig)
    print(f"Wrote three files for {len(p)} providers; {len(eligible)} eligible for review.")

if __name__=="__main__": main()
