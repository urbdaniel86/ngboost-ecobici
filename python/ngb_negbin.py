"""
Distribución Binomial Negativa para NGBoost.

ngboost (versión 0.6.x) no trae una Binomial Negativa, así que la definimos acá.
Para que NGBoost pueda usar una distribución necesita tres cosas:

  1. score(Y):   la regla de scoring. Usamos el log score = -log P(Y).
  2. d_score(Y): el gradiente del score respecto de los parámetros internos.
  3. metric():   la información de Fisher. Con ella NGBoost pasa del gradiente
                 común al gradiente natural.

Parametrización (NB2, la misma que MASS::glm.nb y gamlss NBI):
    E[Y] = mu,   Var[Y] = mu + mu^2 / theta
Los parámetros internos (los que aprende el boosting) son log(mu) y log(theta),
para que mu y theta queden siempre positivos.

Fórmulas (con a = log mu, b = log theta):
    log P(y) = lgamma(y+theta) - lgamma(theta) - lgamma(y+1)
               + theta*log(theta) + y*log(mu) - (theta+y)*log(theta+mu)

    d logP / d a = theta * (y - mu) / (theta + mu)
    d logP / d b = theta * [ digamma(y+theta) - digamma(theta) + log(theta) + 1
                             - log(theta+mu) - (theta+y)/(theta+mu) ]

    Fisher (diagonal: mu y theta son "ortogonales" en esta parametrización)
    I_aa = mu * theta / (theta + mu)
    I_bb = theta^2 * [ sum_{k>=0} P(Y>k)/(theta+k)^2  -  mu / (theta*(theta+mu)) ]
"""

import numpy as np
from scipy.special import digamma, gammaln
from scipy.stats import nbinom

from ngboost.distns.distn import RegressionDistn
from ngboost.scores import LogScore


def _scipy_nb(mu, theta):
    # scipy usa (n, p): n = theta, p = theta / (theta + mu)
    return nbinom(n=theta, p=theta / (theta + mu))


class NegBinLogScore(LogScore):
    def score(self, Y):
        mu, th = self.mu, self.theta
        return -(
            gammaln(Y + th) - gammaln(th) - gammaln(Y + 1)
            + th * np.log(th) + Y * np.log(mu) - (th + Y) * np.log(th + mu)
        )

    def d_score(self, Y):
        mu, th = self.mu, self.theta
        D = np.zeros((len(Y), 2))
        D[:, 0] = -th * (Y - mu) / (th + mu)
        D[:, 1] = -th * (
            digamma(Y + th) - digamma(th) + np.log(th) + 1
            - np.log(th + mu) - (th + Y) / (th + mu)
        )
        return D

    def metric(self):
        mu, th = self.mu, self.theta
        FI = np.zeros((len(mu), 2, 2))
        FI[:, 0, 0] = mu * th / (th + mu)
        # E[trigamma(theta) - trigamma(theta+Y)] = sum_k P(Y>k)/(theta+k)^2
        # La suma se corta donde la probabilidad ya es despreciable
        # (media + 12 desvíos), y P(Y>k) se calcula de una vez para todas las filas.
        # Para ir rápido, se agrupan filas con medias parecidas y cada grupo usa su propio corte.
        k_fila = np.minimum(mu + 12 * np.sqrt(mu + mu**2 / th) + 10, 5000)
        orden = np.argsort(k_fila)
        serie = np.zeros(len(mu))
        for idx in np.array_split(orden, max(1, len(mu) // 250)):
            k = np.arange(int(k_fila[idx].max()))[None, :]
            m_, t_ = mu[idx, None], th[idx, None]
            logpmf = (
                gammaln(k + t_) - gammaln(t_) - gammaln(k + 1)
                + t_ * np.log(t_ / (t_ + m_)) + k * np.log(m_ / (t_ + m_))
            )
            sf = 1.0 - np.cumsum(np.exp(logpmf), axis=1)
            serie[idx] = (np.clip(sf, 0, 1) / (t_ + k) ** 2).sum(axis=1)
        FI[:, 1, 1] = th**2 * (serie - mu / (th * (th + mu)))
        FI[:, 1, 1] = np.maximum(FI[:, 1, 1], 1e-8)
        return FI


class NegativeBinomial(RegressionDistn):
    """Binomial Negativa (NB2) con parámetros mu (media) y theta (dispersión)."""

    n_params = 2
    scores = [NegBinLogScore]

    # pylint: disable=super-init-not-called
    def __init__(self, params):
        self._params = params
        self.logmu = np.clip(params[0], -20, 20)
        self.logtheta = np.clip(params[1], -10, 10)
        self.mu = np.exp(self.logmu)
        self.theta = np.exp(self.logtheta)
        self.dist = _scipy_nb(self.mu, self.theta)

    @staticmethod
    def fit(Y):
        # Punto de partida: momentos de todo el target (como un modelo "nulo").
        m, v = np.mean(Y), np.var(Y)
        theta = m**2 / (v - m) if v > m else 100.0
        return np.array([np.log(m), np.log(theta)])

    def mean(self):
        return self.mu

    def sample(self, m):
        return np.array([self.dist.rvs() for _ in range(m)])

    @property
    def params(self):
        return {"mu": self.mu, "theta": self.theta}
