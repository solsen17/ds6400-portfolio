# Final Exam Planning: Full Transcript

Planning conversation with Claude, November 25, 2026. User messages appear verbatim. Claude's responses appear in full. Tool actions (fetching the page, reading files, running R) are noted in brackets.

---

## User

Can you take a look at my final exam assignment here: https://tgstewart.cloud/ml1/final-exam-2026.html. I'm planning to just do simulation 1, but right now i'm really working to just understand what the expectation is and how I should best proceed with setting up the exploration. I need to really think through and understand the approach, design decisions, and everything I need to do in order to write this up well. I don't know exaclty what the expectations are, so I'm just trying to gain some clarity on how I should work through it. I'm specifically caught up on selecting the right parameterization and what a complete project looks like. Taking this general concept into something concrete is difficult for me. Simulation with generated data is not as comprehensible to me as here's a dataset, test and pick which model you should use. Help me think through my approach and what quesitons I should ask my professor in order to get more clarity.

*[Claude fetched and read the assignment page.]*

## Claude

I read the full assignment page. Here's how I'd frame it, what you need to decide, and what to ask.

### 1. Thinking about simulation

With a real dataset you never know the truth, so all you can check is how well a model predicts. In a simulation you write the truth yourself, which means you can score each method on whether it found the right answer.

So the question isn't "which model fits this data best?" It's "if I gave each method data from this known process, how often would it get the structure right?" One dataset could be a lucky or unlucky draw. That's why you repeat the experiment 500 times and report the distribution of results.

What the true model says:

- **X2 matters**, and its 10 levels fall into **4 groups**: {1}, {2,3}, {4,5,6}, {7–10}. Those group means are 0.5, 1, 1.75 and 2.75.
- **X1 and X3 are pure noise.** The ideal method drops them completely.

So the two questions become concrete:

- **Selection:** does the method keep X2 and drop X1 and X3?
- **Fusion:** does it merge X2's 10 levels into the right 4 groups?

### 2. Parameterization: the core of the assignment

This is the part you're stuck on, and it's the main idea the professor wants you to wrestle with. **The lasso pushes coefficients toward zero, but what a coefficient means depends on how you code the dummy variables.** So "sparsity" depends on the coding you choose.

Here's how the true X2 coefficients look under three codings:

| Coding | Meaning of β_j | True X2 coefficients | Truly zero? |
|---|---|---|---|
| Reference coding, level 1 as baseline | difference from level 1 | 0.5, 0.5, 1.25, 1.25, 1.25, 2.25 ×4 | none |
| Reference coding, level 7 as baseline | difference from level 7 | levels 8, 9, 10 = 0, the others are negative | 3 |
| Sum-to-zero (effect) coding | deviation from the mean of the level effects (1.875) | −1.375, −0.875 ×2, −0.125 ×3, +0.875 ×4 | none, but {4,5,6} are close to 0 |

The same truth is "sparse" or "not sparse" depending on an arbitrary choice. Consequences you should discuss in your write-up:

- **Lasso with reference coding** can only "fuse" a level with the baseline, by setting its coefficient to 0. Two nonzero coefficients come out exactly equal with probability about zero. So plain lasso can't really fuse, and its results change if you pick a different baseline level.
- **Lasso can partly select a variable.** It might keep 3 of X3's 19 dummies. Is X3 "selected" then? You have to define this.
- **Tutz & Gertheiss fusion** penalizes differences between coefficients: Σ|β_i − β_j| over all pairs for nominal variables, or over adjacent levels for ordinal ones. That doesn't depend on which level is the baseline. A variable is dropped when all its levels fuse together, so one penalty handles both selection and fusion.

A defensible plan: use reference coding for the standard lasso, because that's what "usual lasso" means. Then show or argue that the results depend on the baseline, and use that to motivate the fusion penalty. Possibly also run the lasso with full one-hot coding (no baseline) as a symmetric alternative.

**Nominal vs ordinal is a real decision.** The true groups are adjacent levels, so an ordinal (adjacent-differences) penalty would do very well. But choosing it because you know the groups are adjacent uses knowledge of the true model. The honest default is to treat the variables as nominal. Running the ordinal version as a sensitivity check is a nice extra.

### 3. Choosing a third method

Pick one that answers a different question from the other two:

- **Group lasso** treats all dummies of a variable as one unit, so a variable is in or out with no partial selection. It does no fusion, which makes the lasso / group lasso / fusion comparison clean.
- **Adaptive fusion** (weights from an initial unpenalized fit, as in Tutz & Gertheiss) usually fuses more accurately than the unweighted version.
- **A regression tree:** splits on a categorical variable naturally group its levels. Same goals, completely different mechanism.

My recommendation: lasso, nominal fused lasso, and group lasso. If you have time, add adaptive weights as a variant.

Tools: `glmnet` for the lasso, `grpreg` for group lasso, and `smurf` for the fused penalties (it supports `"gflasso"` for nominal and `"flasso"` for ordinal). `gvcm.cat` is another option. In Python you'd likely write the fusion penalty yourself with `cvxpy`. Check these packages work in your setup before committing.

### 4. Tuning: decide once, then apply the same rule to every method

- 10-fold cross-validation, choosing λ either at **minimum CV error** or with the **1-SE rule**, or BIC.
- Worth knowing: λ chosen for best prediction tends to **keep too many variables**, while 1-SE and BIC are sparser. Since selection is one of your goals, this is worth a sentence, and possibly worth reporting both rules.
- Fusion methods may have two tuning parameters. Say how you search over them.

### 5. Metrics: keep three things separate

The assignment asks for prediction, selection and structure recovery as distinct results. Justify each metric.

| Question | Metric | Why |
|---|---|---|
| Prediction | Error between estimated and true means. You know the true mean for all 3×10×20 = 600 combinations, so you can compute it exactly instead of using a noisy test set. | Isolates estimation error from irreducible noise. |
| Selection | Share of the 500 runs in which each variable is selected; share where exactly {X2} is selected. Define "selected" (e.g., any nonzero or non-fused coefficient). | Separates true positives (X2) from false positives (X1, X3). |
| Fusion | Of X2's 45 level pairs, 10 are truly equal and 35 are not. Report the share of truly-equal pairs fused and truly-different pairs kept apart. Also the Adjusted Rand Index against the true 4-group partition, and the number of estimated groups. | Pair counts are easy to interpret; ARI is a standard single-number summary. |

Report Monte Carlo standard errors (SD / √500) for every average.

### 6. Figures that would make this publication-ready

1. Boxplots of prediction error by method.
2. Bar chart of selection rates: variable × method.
3. **Co-fusion heatmaps** (likely your best figure): a 10×10 grid per method, where each cell is the share of runs in which levels i and j were fused. Put the true block structure beside them.
4. Estimated X2 level effects across runs, with lines at the true values. This shows shrinkage bias directly.
5. One summary table: all metrics, mean ± standard error.

### 7. What a complete write-up looks like

1. **Goal:** the two questions, in one paragraph.
2. **Data-generating process:** equations, how the X's are generated, seed.
3. **Methods:** each objective function written out mathematically, plus the parameterization and its justification.
4. **Tuning:** how λ is chosen.
5. **Metrics:** definitions and justification.
6. **Results:** figures and table.
7. **Discussion:** why each method behaved as it did, tied back to parameterization, sparsity and shrinkage (that's an explicit rubric item). Plus limitations: a single data-generating process, N = 200, about 10 observations per X3 level.
8. **Recommendation.**

**Workflow:** generate one dataset, fit every method, and inspect the coefficients by hand until you understand them. Then write `sim_one(seed)`, which returns one row of metrics. Debug with about 20 runs, then scale to 500 using the course's parallel-processing page. There's an oral component, and the assignment says a gap between your written and oral answers is penalized. Doing the single-dataset step yourself is what will let you explain the results.

### 8. Questions for your professor

Many choices are meant to be yours ("make and justify" is part of the grade). So ask about scope and ambiguity, not "which should I pick?":

1. **How should X1–X3 be generated?** Independent, uniform levels? A fresh X design for every dataset, or one fixed design?
2. **Nominal or ordinal?** Is it fair to treat X2 as ordinal, or does that count as using knowledge of the true model?
3. **Fusion for the plain lasso:** is it acceptable that the lasso can only fuse a level with the baseline? Or do you expect a post-hoc grouping step so the comparison is fair?
4. **Partial selection:** is it OK for me to define my own rule for when a variable counts as selected (e.g., any nonzero dummy) and justify it?
5. **Third method:** does group lasso or a tree count as "your own design," or should it be a fusion variant?
6. **Packages:** can I use existing implementations like `smurf` or `gvcm.cat`, or do you expect me to implement the fusion penalty myself?
7. **Scope:** roughly how many figures or pages? Is a well-done Simulation 1 enough for an A-range grade, or is Simulation 2 needed for that?
8. **Oral component:** when is it and what format?

I can help you build the single-dataset prototype next: generate the data, fit the three methods, and print the coefficients under each coding, so you can see the parameterization issue for yourself before scaling up.

---

## User

This is really helpful, thanks. A few questions I want to get clarity on. 1. In parameterization, can i not choose sum-to-zero (effect) coding / deviation parameterization as our course calls it, and use that for all of the methods i'm testing? I thought lasso would still push those parameters to zero, but i'll just have a different interpretation. 2. I'm going to work on the nominal groups rather than ordinal, and I plan to do the standard lasso, group lasso, and fused penalties as the comparison, with trees as an "as time allows" possibility. 3. In the prediction metric section, I was under the impression that we're going to compare how well the model that is produced by each method performs in prediction on some held out test set, but that doesn't seem to align with your description. Since we have the true model, is the prediction assessment something that determines how well the parameters were estimated instead? 4. In all of the testing, we're still trying to ensure that x1 and x3 get dropped out, i assume. So i don't want to just focus on parameterization of X2, right? i need to consider everything. How does interactions fit into this? Does that play in to my parameterization decision?

## Claude

### 1. Can you use sum-to-zero (deviation) coding for every method?

Yes. It's a defensible choice, and you're right that the lasso still pushes those coefficients toward zero. One thing to sharpen, though: the coding changes more than how you read the coefficients.

- **Unpenalized OLS:** coding only changes interpretation. Every coding gives the same fitted values.
- **Penalized fits:** coding changes the fit itself. The penalty pulls coefficients toward zero, and the coding decides what "zero" means. That's the "consequences" part the rubric asks you to explain.

Under sum-to-zero coding, zero means "this level equals the average of the level effects." Here's what that does in each method:

| Method | What sum-to-zero coding does |
|---|---|
| **Lasso** | Shrinks every level toward the average. True X2 deviations are −1.375, −0.875 (×2), −0.125 (×3), +0.875 (×4), so no X2 coefficient is truly zero. The lasso will likely set levels {4,5,6} to 0 because they're close to the mean. That accidentally fuses one true group. But the lasso can only fuse levels *at zero*, so it can recover at most one group. Reference coding has the same limitation; it just fuses at the baseline level instead. |
| **Lasso, subtle point** | R's `contr.sum` estimates K−1 coefficients. The last level is implied as −(sum of the others) and is **never penalized directly**, so the penalty isn't fully symmetric across levels. Mention this. You can avoid it by penalizing all K deviations, but `glmnet` can't impose a sum-to-zero constraint, so you'd need to explain whatever approximation you use. |
| **Group lasso** | `grpreg` orthonormalizes each group by default. That makes the fit essentially independent of the coding, so coding only affects interpretation here. Worth saying in the write-up. |
| **Fused lasso** | The penalty is on differences between levels, and those differences are the same under any coding. So the fit doesn't depend on the coding either. Sum-to-zero also fits fusion neatly: if all levels of a variable fuse, they're equal and sum to zero, so they're all 0. The variable drops out automatically. |

**Related decision: standardization.** `glmnet` standardizes columns by default. With effect-coded columns (values −1/0/1), standardizing changes how hard each level is penalized. Pick `standardize = TRUE` or `FALSE` and justify it.

Check your package's factor handling as well. I think `smurf` uses a reference category internally. Since fused fits don't depend on the coding, you can convert its estimates to deviation form afterward so all methods are reported the same way.

### 2. Nominal fusion; lasso, group lasso and fused lasso, plus trees if time allows

That's a solid plan. The three methods line up well:

- **Lasso** handles selection only, one coefficient at a time, and does almost no fusion.
- **Group lasso** handles selection one whole variable at a time, with no fusion.
- **Fused lasso** handles both.

Group lasso will look poor on fusion simply because it doesn't try to fuse. Present it as a baseline for that question, not as a failure.

One practical detail: solvers return values like 0.4999 and 0.5001, not exact ties. Choose a tolerance for "fused" (e.g., |β_i − β_j| < 1e-6) and state it.

### 3. Prediction: test set or true model?

Both, and they measure the same thing. It's still **prediction**, not parameter estimation.

On a large fresh test set from the same data-generating process:

Test MSE ≈ σ² + E[(f̂(X) − f(X))²] = 1 + (how far your predicted means are from the true means)

The σ² = 1 is the same for every method, so it can't separate them. The second term is the part that differs. Because you know f, you can compute that term exactly instead of estimating it with test-set noise. With uniform independent levels, it's the average of (f̂ − f)² over the 600 cells.

To clear up a possible misunderstanding:

- **Don't split your 200 observations** into train and test. Fit on all 200 and use CV within them for tuning.
- "Held-out" here means **new data you generate**, e.g., 10,000 fresh observations.

Either approach is fine. If your course's performance-measures chapter uses test MSE, use that, and add a sentence noting it equals 1 + the exact error.

Parameter estimation error, such as ‖β̂ − β‖², is a different thing, and its value depends on the coding. Prediction error doesn't depend on the coding. That's another good reason to use prediction error for the first question.

### 4. Do X1 and X3 matter? Where do interactions fit?

**Yes, all three variables matter.** The coding applies to all three, and X1 and X3 are the whole selection question.

- **The true zeros for X1 and X3 don't depend on coding.** Under any coding, their true coefficients are all zero, so "did it drop X1 and X3?" has the same right answer for every coding. Only X2's true sparsity depends on the coding. That's a nice point to make explicitly.
- **The coding still affects how easily they get dropped.** X3 has 19 coefficients under the lasso, so there are 19 chances for a false positive. Expect the lasso to often keep a few X3 dummies, which is partial selection. Group lasso and fused lasso treat X3 as a unit and should do better.
- **Penalty weighting.** Group lasso weights each group by √(group size). X3's group is large, so think about whether that's fair across variables with 3, 10 and 20 levels.

**Interactions:** you don't need them in Simulation 1.

- The true model is additive, and the assignment says to fit a regression on the three categorical predictors. Main effects only, stated as an assumption, is appropriate.
- Adding even X2×X3 would mean 9 × 19 = 171 more parameters with N = 200, which is impractical.

Interactions do give you one more argument for sum-to-zero coding:

- Under reference coding, a main effect in an interaction model is the effect **at the baseline level** of the other variable.
- Under sum-to-zero coding, it's the effect **averaged over** the other variable's levels.

That's a classical reason to prefer deviation coding. Mention it in a sentence or two as a further reason for your choice and as a link to Simulation 2, where interactions are the whole point. If you want to be sure, ask your professor: "Should Simulation 1 consider interaction terms, or are main effects sufficient given the additive true model?"

**Suggested next step:** take one simulated dataset and fit the lasso under `contr.treatment` and under `contr.sum`. Compare the fitted values and see which X2/X3 coefficients go to zero. Seeing the fits differ on real numbers will make point 1 concrete, and it's good preparation for the oral component. I can write that script with you if you'd like.

---

## User

1. I think i'm still pretty confused about the parameterization stage. Does this decision not really matter for group lasso and fused lasso? 3. I think that makes sense now. Yes our course used MSE, so that's my plan for this. Prediction error is mse right? 4. I'll ask my professor if we need the interactions, but assume no for now. Is there a step I should take in the write up that explores the relationships of my predictors with the outcome to motivate some of these decisions? Or does it all have to do with the methods and the math around them rather than the data?

## Claude

### 1. Parameterization: when does the coding change the fit?

A coding is just a way of writing down the same level means as coefficients. Different codings give different numbers for the same means. The penalty is computed from those numbers. So the test is: **if you write the penalty in terms of the level means, does it come out the same under every coding?**

**Toy example:** one variable with 3 levels whose true means are 1, 1 and 3.

| Coding | Coefficients | Lasso penalty Σ\|β\| | Fused penalty Σ\|μᵢ − μⱼ\| |
|---|---|---|---|
| Reference, level 1 baseline | (0, 2) | 2 | \|1−1\| + \|1−3\| + \|1−3\| = **4** |
| Reference, level 3 baseline | (−2, −2) | 4 | **4** |
| Sum-to-zero (R's `contr.sum`) | (−⅔, −⅔) | 4/3 | **4** |

- **Lasso:** the same means get a different penalty under each coding. The lasso therefore favors different solutions, so **coding changes the fit**.
- **Fused lasso:** it penalizes differences between level means, and those differences don't depend on the coding. **Coding does not change the fit.**
  - Caveat: some fused implementations add a separate lasso term on the coefficients themselves (a second λ). That part does depend on the coding. Check what your package does.
- **Group lasso:** in general it does depend on the coding, because ‖β‖₂ changes with coding. But `grpreg` orthonormalizes each group's columns by default, and that removes the dependence. So it **doesn't depend on the coding as implemented**. Say this explicitly, because it comes from the software, not from group lasso itself.

**So does the decision still matter? Yes, for three reasons:**

1. It directly affects the standard lasso, which is one of your required methods.
2. You need one consistent coding to **report and compare** coefficients across all methods. Deviation coding gives you that.
3. Explaining *why* the coding matters for the lasso but not for the others is exactly what the rubric item "accurate explanations of parameterization" is testing.

Your justification can be: *"I use deviation coding throughout. For the lasso it determines what is shrunk toward (the average level rather than an arbitrary baseline). For group and fused lasso the fit is coding-invariant, so the choice affects only how estimates are reported."*

Putting the toy table in your write-up would make that argument concrete for a reader.

### 3. Is prediction error MSE?

Close. "Prediction error" is the concept, and MSE is the measure you use for it:

Test MSE = (1/n_test) Σ (y_test − ŷ)²

In each replicate, generate one fresh test set and score **all methods on that same test set**. The comparison is then paired, so differences between methods aren't blurred by test-set luck. Remember the floor is σ² = 1. No method can beat about 1.0, so report MSE − 1 or note the floor.

### 4. Should you explore the data to motivate decisions?

Not in the usual EDA sense. You designed the data, so looking at a simulated dataset and noticing that X2's levels seem to cluster, then choosing a method because of that, would be using knowledge of the true model.

**Motivate your modeling choices from the problem setup:** what a real analyst would know. That's three nominal categorical predictors of unknown relevance, and the goal of selection and fusion. Then add the method properties from point 1.

**What does belong in the write-up is analyzing the data-generating process.** That tells the reader how hard the problem is and helps explain your results:

- **Signal-to-noise:** Var(f(X)) ≈ 0.65 against σ² = 1, so the true R² is about 0.40. That's moderate signal.
- **Observations per level:** with N = 200, expect about 20 per X2 level and only about 10 per X3 level. Small X3 cells make X3's coefficients noisy, so expect more false positives there.
- **Gap sizes:** X2's group means are 0.5 → 1 → 1.75 → 2.75, gaps of 0.5, 0.75 and 1.0.
  - With about 20 observations per level, the standard error of a difference between two level means is roughly √(2/20) ≈ 0.32.
  - The 0.5 gap is only about 1.6 standard errors, so expect {1} vs {2,3} to be the hardest boundary to recover.
  - Making a prediction like that ahead of time, then checking it against your co-fusion heatmap, is a strong move in the discussion section.
- **One illustrative figure:** Y by X2 level for a single simulated dataset, with the true means overlaid. Label it as an illustration of the problem, not as input to your choices.

In short: your modeling choices come from the problem and the math, and the analysis of the data-generating process explains why your results come out the way they do.

---

## User

1. what if i use gglasso instead? 4. OKay, please take a look at "Data generation.qmd" in ds6400-portfolio/ and tell me how i've done with starting things out. Review my notes and comments and contextualize what i've started exploring according to my questions.

*[Claude read `Data generation.qmd`, `_quarto.yml`, `Final Exam.qmd`, `r-categorical-parameterization.qmd` and `parameterization-shrinkage-sparsity.qmd`. It checked which R packages were installed (only `glmnet` was) and ran the data-generation code with seed 17 in a scratch script. It inspected the level counts and the full-interaction model, simulated 500 datasets to look at the smallest X3 level count, and fit the lasso under both codings.]*

## Claude

### 1. What if you use `gglasso`?

Then the coding does matter for your group lasso, and you'd need to say so in the write-up.

The group lasso penalizes the size of each variable's whole coefficient vector, ‖β_g‖₂. With the toy example from before (true means 1, 1, 3):

- Reference coding gives β = (0, 2), so ‖β‖₂ = 2.
- Sum-to-zero coding gives β = (−⅔, −⅔), so ‖β‖₂ ≈ 0.94.

The same level means get a different penalty, so the fit can change, including whether a variable is dropped.

`grpreg` avoids this by orthonormalizing each group's columns before fitting. That makes the penalty measure the size of the group's fitted contribution, which doesn't depend on the coding. As far as I know, `gglasso` doesn't do this; check `?gglasso` to confirm. Your options:

- **Use `grpreg` (recommended).** The fit doesn't depend on the coding, and you can cite that as a property of the method.
- **Use `gglasso` with your deviation coding,** and state that the coding choice applies to the group lasso too.
- **Use `gglasso` but orthonormalize each group yourself** (a QR decomposition per group), then transform the estimates back. This is more work for the same result as `grpreg`.

Neither package is installed yet. Only `glmnet` is, so you'll need `install.packages(...)` whichever you pick.

### 2. Review of `Data generation.qmd`

I ran your code with your seed (17) to check it. You're off to a good start. The data generation is correct, you stated your sampling assumption, and you're already asking what the design matrix really is. Below is each section, tied to your earlier questions.

#### Data-generating function: correct, with small improvements

- ✅ `levels = 1:3` (and so on) is a good catch. It keeps every level in the factor even when a level happens to get no observations.
- ✅ Saying you sample uniformly because the assignment doesn't specify is exactly the kind of justified assumption you want. Also state that the predictors are **independent** and that **each replicate draws new X's**.
- **Suggestion:** store the truth as data instead of nested `ifelse`s:
  ```r
  mu_X2 <- c(0.5, 1, 1, 1.75, 1.75, 1.75, 2.75, 2.75, 2.75, 2.75)
  true_group_X2 <- c(1, 2, 2, 3, 3, 3, 4, 4, 4, 4)
  Y <- mu_X2[X_2] + rnorm(n)
  ```
  You'll reuse `mu_X2` to compute the true means for the prediction metric, and `true_group_X2` to score fusion. Defining the truth once means the data generation and the scoring can't drift apart.
- **For 500 replicates:** pass a seed into the function (`set.seed(i)` for replicate `i`) rather than relying on one global seed. That keeps runs reproducible, including in parallel.
- **An edge case to plan for:** with N = 200, a given X3 level gets zero observations with probability about 3.5×10⁻⁵. Across 20 levels and 500 datasets, there's roughly a 30% chance that **at least one dataset has an empty X3 level**. That level's column would be all zeros: `lm` would return NA, and the `contr.sum` deviations would get awkward. Decide how to handle it, for example by redrawing the dataset or letting the penalized fits set that coefficient to 0, and document it.
- Minor: the comment says "Install packages" but the code loads them, and `n_obs <- n` is redundant.

#### "EDA" section: rename it to "illustrating the problem"

This connects to your earlier question about exploring the data. The boxplots are fine, but present them as *what the methods are up against*, not as evidence for your modeling choices. Two additions would make this section useful:

- **Overlay the true means** on the X2 boxplot.
- **Report the level counts.** In your dataset, X2 levels have 12–30 observations and X3 levels have 3–17. Across 500 simulated datasets, the smallest X3 level count has a median of 5, and in 18% of datasets some X3 level has 3 or fewer observations. That's direct support for "expect noisy X3 coefficients and false positives."

#### The `lm` fit: keep it and make it a method

Your interpretation of reference cell coding is correct. Better still, this fit is the case for regularization: OLS estimates all 31 parameters and gives X1 and X3 nonzero coefficients even though they're pure noise. **Add OLS as an unpenalized baseline** in the comparison. It costs almost nothing and gives the reader something to compare against for prediction MSE and coefficient estimates.

#### The model equation: you were right to flag it

`B0 + B1*X1 + …` treats the X's as numbers. The precise version, which the rubric's "mathematically expressed with appropriate precision" item asks for, under reference coding is:

$$E[Y\mid X] = \beta_0 + \sum_{j=2}^{3}\alpha_j I(X_1=j) + \sum_{k=2}^{10}\beta_k I(X_2=k) + \sum_{l=2}^{20}\gamma_l I(X_3=l)$$

Under your deviation coding it's the same form with all levels included (j = 1 to 3, and so on), plus the constraints Σα_j = Σβ_k = Σγ_l = 0. Write both, then say which one you use and why.

#### The full-interaction cell-means model: what actually got created

Your `[INCORRECT]` note is right. For categorical predictors, `X_1:X_2:X_3 - 1` doesn't multiply variables together. It creates **one indicator per combination of levels**, giving 3 × 10 × 20 = **600 columns**, and each coefficient is the sample mean of Y in that cell. This is the **saturated model**. In your dataset:

- Only **169 of the 600 cells contain any data**, so **431 coefficients are NA** (columns of all zeros can't be estimated).
- **140 cells have exactly one observation.** Their coefficient is that single Y value, so the fit memorizes them.
- That leaves **31 residual degrees of freedom**.

So your exploration has answered your interactions question: a full interaction model can't be estimated sensibly at N = 200. The true model is additive, so main effects only is justified. A short paragraph saying this would be a good part of your write-up, because it shows the decision came from reasoning.

#### Something to add next: evidence for the parameterization choice

I fit the lasso on your dataset at a fixed λ = 0.1 under reference coding and under sum-to-zero coding:

- Fitted values differed by up to **0.83**.
- Reference coding kept **11** coefficients and sum-to-zero kept **9**.

That's the claim from point 1, shown on your own data. Put a short chunk like this in the doc right after the `model.matrix` discussion:

```r
X_t <- model.matrix(~ X_1 + X_2 + X_3, d)[, -1]
X_s <- model.matrix(~ X_1 + X_2 + X_3, d,
        contrasts.arg = list(X_1 = contr.sum, X_2 = contr.sum, X_3 = contr.sum))[, -1]
```

#### Your supplemental notes

`r-categorical-parameterization.qmd` is mostly accurate. One correction: the claim that the weighted-deviation intercept equals the sample mean of Y holds exactly only for a single-factor model. In your three-factor additive model it's only approximately true.

#### Housekeeping

- `Final Exam.qmd` is empty so far. Its sections can follow the eight-part outline from earlier.
- The filename `Data generation.qmd` has a space, which turns into `%20` in the rendered book's URLs. Consider renaming it to something like `08_Final_Data_Generation.qmd`, and update `_quarto.yml` to match.

#### Suggested next steps, in order

1. Refactor `generate_data()` to store the truth as data, take a seed, and handle empty levels.
2. Write out the model equations and your deviation-coding justification, including the lasso comparison above.
3. On this one dataset, fit OLS, the lasso, `grpreg`, and the fused lasso, then inspect the coefficients by hand.
4. Wrap that in `sim_one(seed)`, which returns one row of metrics.

I can help with step 3 whenever you're ready. I'd keep the edits to your files in your hands, though, since you need to be able to explain them in the oral part.

---

## User

Thanks for all of this. I need to take a break and pick back up later. Can you summarize the key points, questions remaining for me to ask / address with my professor, and the next steps i need to take into a new qmd file and put it in my portfolio directory? Also make a separate copy of the full transcript of this conversation just in case I need to reference it later.

## Claude

*[Claude created `final-exam-planning-notes.qmd` (summary, professor questions, next steps) and this transcript, `final-exam-planning-full-transcript.md`, in `ds6400-portfolio/`.]*
