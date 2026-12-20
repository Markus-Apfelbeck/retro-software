# CalcSim Chess IBM 5100 APL: source as typed into IBM 5100 APL (lines starting with # are notes, not typed)
# Board B: 120-vector (10 x 12 mailbox), always seen from the side to move (own pieces 1-6 = P N B R Q K,
# the opponent's negative, off the board 7 or -7); a1 = 92, h1 = 99, a8 = 22, h8 = 29; "up" is -10.
∇INIT;Y
FL←,⊖12 10⍴⍳120
DN←¯21 ¯19 ¯12 ¯8 8 12 19 21
DK←¯11 ¯10 ¯9 ¯1 1 9 10 11
DR←¯10 ¯1 1 10
DB←¯11 ¯9 9 11
D8←DR,DB
RM←1 1 1 1 0 0 0 0
RI←(⍳8)∘.+7⍴0
VL←0 100 320 330 500 900 20000
CW←0 3 2 1 0 ¯2
SQ←,(10+10×⍳8)∘.+1+⍳8
CH←'.PNBRQKⓅⓃⒷⓇⓆⓀ'
Y←⌊|4.5-⍳8
CN←120⍴0
CN[SQ]←,6-Y∘.+Y
PA←120⍴0
PA[SQ]←,(7-⍳8)∘.×3 3 4 8 8 4 3 3
VK←0 100 320 330 500 900 0
LV←2
NX←6
∇
# GEN: every pseudo-legal move of the side to move, as a 3-row matrix (from, to, promotion piece or 0)
∇M←GEN;I;P;O;A;D;Q;V;J;F;T
I←B[SQ]
I←(I>0)/SQ
P←B[I]
O←(P=2)/I
A←(P=6)/I
F←(,O∘.+0×DN),,A∘.+0×DK
T←(,O∘.+DN),,A∘.+DK
V←B[T]
J←(V<1)∧V>¯7
F←J/F
T←J/T
O←(P∊4 5)/I
A←(P∊3 5)/I
D←(,(0×O)∘.+DR),,(0×A)∘.+DB
O←(,O∘.+0×DR),,A∘.+0×DB
Q←O
L1:→(0=⍴Q)/L2
Q←Q+D
V←B[Q]
J←(V<1)∧V>¯7
F←F,J/O
T←T,J/Q
J←V=0
O←J/O
D←J/D
Q←J/Q
→L1
L2:O←(P=1)/I
J←0=B[O-10]
A←J∧(O>80)∧0=B[O-20]
F←F,(J/O),A/O
T←T,(J/O-10),A/O-20
Q←(O-11),O-9
V←B[Q]
J←((V<0)∧V>¯7)∨Q=E
F←F,J/O,O
T←T,J/Q
J←(B[F]=1)∧T<30
P←5×J
A←J/F
Q←J/T
F←F,A,A,A
T←T,Q,Q,Q
P←P,((⍴A)⍴4),((⍴A)⍴3),(⍴A)⍴2
J←C[1]∧(B[99]=4)∧∧/0=B[97 98]
A←C[2]∧(B[92]=4)∧∧/0=B[93 94 95]
F←F,(J/96),A/96
T←T,(J/98),A/94
P←P,(J/0),A/0
M←(3,⍴F)⍴F,T,P
∇
# MAP BB: the squares the negative side of BB attacks: row 1 the least attacker's value (0 none), row 2 the
# number of attackers; the positive king is taken off the board, so a slider attacks through it
∇Z←MAP BB;I;P;O;A;D;Q;V;J;W;TL;WL
I←BB[SQ]
I←(I<0)/SQ
P←-BB[I]
BB[BB⍳6]←0
O←(P=2)/I
TL←,O∘.+DN
WL←(⍴TL)⍴320
O←(P=6)/I
TL←TL,,O∘.+DK
WL←WL,(8×⍴O)⍴20000
O←(P=1)/I
TL←TL,(O+9),O+11
WL←WL,(2×⍴O)⍴100
O←(P∊4 5)/I
A←(P∊3 5)/I
D←(,(0×O)∘.+DR),,(0×A)∘.+DB
W←(,VL[1+P[I⍳O]]∘.+0×DR),,VL[1+P[I⍳A]]∘.+0×DB
O←(,O∘.+0×DR),,A∘.+0×DB
Q←O
L1:→(0=⍴Q)/L2
Q←Q+D
V←BB[Q]
TL←TL,Q
WL←WL,W
J←V=0
D←J/D
Q←J/Q
W←J/W
→L1
L2:Z←2 120⍴0
O←⍒WL
Z[1;TL[O]]←WL[O]
TL←TL[⍋TL]
J←((1↓TL)≠¯1↓TL),1
O←J/⍳⍴TL
Z[2;TL[O]]←O-¯1↓0,O
∇
# K INCHK BB: is the king on K attacked on board BB
∇Z←K INCHK BB;Y;V;N;P
Y←1⌈120⌊K+D8∘.×⍳7
V←BB[Y]
N←V≠0
P←+/(N∧~0,0 ¯1↓∨\N)×V
Z←∨/((P∊¯4 ¯5)∧RM)∨(P∊¯3 ¯5)∧~RM
Z←Z∨(∨/¯2=BB[K+DN])∨∨/¯1=BB[K-11 9]
∇
# LEGAL: GEN filtered by the king's eight rays (checks and pins) and the attack map
∇M←LEGAL;K;Y;V;N;C1;F1;P1;C2;Q2;P2;CK;PN;KN;NC;BL;PR;PL;A;F;T;J;X;Q;I;BB;W
M←GEN
K←B⍳6
AM←MAP B
A←AM[1;]≠0
Y←1⌈120⌊K+D8∘.×⍳7
V←B[Y]
N←V≠0
C1←∨\N
F1←N∧~0,0 ¯1↓C1
P1←+/F1×V
N←N∧~F1
C2←∨\N
Q2←~0,0 ¯1↓C2
P2←+/(N∧Q2)×V
CK←((P1∊¯4 ¯5)∧RM)∨(P1∊¯3 ¯5)∧~RM
PN←(P1>0)∧(P1<7)∧((P2∊¯4 ¯5)∧RM)∨(P2∊¯3 ¯5)∧~RM
KN←((¯2=B[K+DN])/K+DN),(¯1=B[K-11 9])/K-11 9
NC←(+/CK)+⍴KN
BL←120⍴NC=0
BL[KN]←1
BL[(,(CK∘.∧7⍴1)∧~0,0 ¯1↓C1)/,Y]←1
PR←120⍴0
PR[PN/+/F1×Y]←PN/⍳8
PL←120⍴0
W←,(PN∘.∧7⍴1)∧Q2
PL[W/,Y]←W/,RI
F←M[1;]
T←M[2;]
X←B[F]=6
J←(~X)∧(NC<2)∧BL[T]∧(PR[F]=0)∨PR[F]=PL[T]
J←J∨X∧~A[T]
Q←X∧2=|T-F
J←J∧~Q∧A[K]∨A[⌊(F+T)÷2]
X←((B[F]=1)∧T=E)/⍳⍴F
EP:→(0=⍴X)/DONE
I←X[1]
X←1↓X
BB←B
BB[F[I],T[I]+10]←0
BB[T[I]]←1
J[I]←~K INCHK BB
→EP
DONE:M←J/M
∇
∇MAKE V;F;T;X;R
F←V[1]
T←V[2]
X←B[F]
B[((X=1)∧T=E)/T+10]←0
→(~(X=6)∧2=|T-F)/M1
R←(2 2⍴99 97 92 95)[1+T=94;]
B[R]←0 4
M1:B[T]←X+(V[3]≠0)×V[3]-X
B[F]←0
C←C∧~((F=96)∨F=99),((F=96)∨F=92),(T=29),T=22
E←((X=1)∧F=T+20)×FL[F-10]
B←-B[FL]
C←C[3 4 1 2]
S←-S
MV←0
∇
∇N←PERFT D;M;I;B0;E0;C0;S0
M←LEGAL
N←(⍴M)[2]
→(D<2)/0
N←0
I←0
B0←B
E0←E
C0←C
S0←S
L1:→(I≥(⍴M)[2])/0
I←I+1
MAKE M[;I]
N←N+PERFT D-1
B←B0
E←E0
C←C0
S←S0
→L1
∇
# SETUP: 64 squares from a8 (. empty, PNBRQK white, underscored black), side W/B, castling KQ and
# underscored KQ or -, en passant square or --
∇SETUP X;Y;Z
Y←CH⍳64↑X
Z←((Y-1)×Y<8)-(Y-7)×Y>7
B←120⍴7
B[SQ]←Z
S←1-2×'B'=X[66]
C←'KQⓀⓆ'∊X[67+⍳4]
E←0
→('-'=X[73])/L1
E←(10×10-'12345678'⍳X[74])+1+'ABCDEFGH'⍳X[73]
L1:MV←0
→(S=1)/0
B←-B[FL]
C←C[3 4 1 2]
E←(E≠0)×FL[1⌈E]
∇
# GAIN: each move's value change for the mover: the captured piece, the piece-square difference, promotion
∇G←GAIN M;F;T;P;X;Y
F←M[1;]
T←M[2;]
P←M[3;]
X←B[F]
Y←(0⌈-B[T])+(X=1)∧T=E
G←VL[1+Y]+(CW[X]×CN[T]-CN[F])+(X=1)×PA[T]-PA[F]
G←G+(P≠0)×VL[1+P]-100
∇
# THINK. Level 1 scores every legal move at once: its gain, plus the value it rescues from an attacked
# square, minus the value it puts en prise (static exchange from the two attack maps). Level 2 takes the NX
# best of those, makes each, and subtracts the opponent's best capture reply (every reply at once, from the
# attack maps of the new position); a reply is worth at least 0.
∇V←THINK;M;G;F;T;X;W;U;A;D;H;O;I;BS;SC;B0;E0;C0;S0;R;TH;Q
→(MV=1)/L0
M←LEGAL
→L9
L0:M←ML
L9:V←⍳0
→(0=(⍴M)[2])/0
G←GAIN M
D←(MAP-B[FL])[;FL]
A←AM[1;]
F←M[1;]
T←M[2;]
X←B[F]
W←VK[1+X]
U←W+(M[3;]≠0)×VK[1+M[3;]]-100
H←G+((A[F]≠0)×W-(D[2;F]≠0)×W⌊A[F])
H←H-(A[T]≠0)×U-((D[2;T]-~(X=1)∧(T-F)∊¯10 ¯20)>0)×U⌊A[T]
O←⍒H-X÷10
V←M[;O[1]]
→(LV<2)/0
O←NX↑O
F←T←X←W←U←A←D←H←0
BS←¯1E9
I←0
B0←B
E0←E
C0←C
S0←S
L1:→(I≥⍴O)/0
I←I+1
MAKE M[;O[I]]
TH←MAP-B[FL]
D←(MAP B)[;FL]
X←-B[FL]
Q←(X[SQ]>0)/SQ
W←VK[1+X[Q]]
R←0⌈⌈/(TH[1;Q]≠0)×W-(D[2;Q]≠0)×W⌊TH[1;Q]
SC←G[O[I]]-R
B←B0
E←E0
C←C0
S←S0
→(SC≤BS)/L1
BS←SC
V←M[;O[I]]
→L1
∇
∇SHOW;R;Z
R←B
→(S=1)/L1
R←-B[FL]
L1:Z←R[SQ]
Z←CH[1+(|Z)+6×Z<0]
⎕←(8 1⍴'87654321'),' ',(16⍴1 0)\8 8⍴Z
⎕←'  A B C D E F G H'
∇
∇Z←NAME V;Q
Q←V[1 2]
→(S=1)/L1
Q←FL[Q]
L1:Z←,('ABCDEFGH'[10|Q-1]),[1.5]'12345678'[10-⌊(Q-1)÷10]
Z←Z,(V[3]≠0)/'.PNBRQ'[1+V[3]]
∇
∇Z←SQX X
Z←(10×10-'12345678'⍳X[2])+1+'ABCDEFGH'⍳X[1]
→(S=1)/0
Z←FL[Z]
∇
# GO: the 5100 moves for the side to move, shows the board, and finds mate, stalemate or check
∇GO;V
V←THINK
→(0=⍴V)/L1
⎕←'MY MOVE ',NAME V
MAKE V
SHOW
ML←LEGAL
MV←1
→(0<(⍴ML)[2])/L2
L1:⎕←(2 9⍴'STALEMATECHECKMATE')[1+(B⍳6) INCHK B;]
→0
L2:→(~(B⍳6) INCHK B)/0
⎕←'CHECK'
∇
# MOVE 'E2E4' (a fifth letter N B R Q chooses a promotion; Q if none): the move, then the 5100's reply
∇MOVE X;F;T;P;I
→(MV=1)/L0
ML←LEGAL
MV←1
L0:→(0<(⍴ML)[2])/L1
⎕←'GAME OVER'
→0
L1:F←SQX X[1 2]
T←SQX X[3 4]
P←5
→(4≥⍴X)/L2
P←1+'NBRQ'⍳X[5]
L2:I←((ML[1;]=F)∧(ML[2;]=T)∧(ML[3;]=0)∨ML[3;]=P)⍳1
→(I≤(⍴ML)[2])/L3
⎕←'ILLEGAL MOVE'
→0
L3:MAKE ML[;I]
GO
∇
∇NEW
B←120⍴7
B[SQ]←(-4 2 3 5 6 3 2 4),(8⍴¯1),(32⍴0),(8⍴1),4 2 3 5 6 3 2 4
E←0
C←1 1 1 1
S←1
MV←0
SHOW
∇
∇CHESS
⎕←'CHESS 5100 APL. MOVE ''E2E4'' ENTERS A MOVE, GO LETS THE 5100'
⎕←'MOVE. LV←1 OR LV←2: SEARCH DEPTH (PLIES). NEW: A NEW GAME.'
NEW
∇
