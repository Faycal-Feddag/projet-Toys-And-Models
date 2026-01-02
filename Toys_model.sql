##-- VENTES : Chiffre d'affaires par mois et par région + taux d'évolution mensuel
#A voir avec PowerBI
SELECT SUM(amount) AS chiffre_d_affaires, DATE_FORMAT(paymentDate, '%Y-%m') AS month_year, DATE_FORMAT(paymentDate, '%Y') AS year, DATE_FORMAT(paymentDate, '%m') AS month, customers.country, customers.state
FROM payments JOIN customers
ON customers.customerNumber = payments.customerNumber
GROUP BY month_year, year, month, customers.country, customers.state;

##-- VENTES : Produits les plus/moins vendus par catégorie : Identifier les produits les plus performants dans chaque catégorie.
SELECT p.productLine AS categorie,
    p.productName AS produit,
    SUM(od.quantityOrdered) AS total_vendus,
    SUM(od.quantityOrdered * od.priceEach) AS chiffre_affaires
FROM orderdetails od
JOIN products p ON od.productCode = p.productCode
GROUP BY p.productLine, p.productName
ORDER BY p.productLine, total_vendus DESC;

##-- VENTES : La marge brute par produit: Mesurer la marge brute et en déduire les produits/catégories les plus/moins rentables.
# Par produit
SELECT products.productLine, products.productName, products.productCode, AVG(priceEach - buyPrice) AS margeBrute
FROM products
JOIN orderdetails
ON products.productCode = orderdetails.productCode
JOIN orders
ON orderdetails.orderNumber = orders.orderNumber
GROUP BY products.productName, products.productCode, products.productLine
ORDER BY margeBrute ASC;

##-- VENTES : La marge brute par catégorie : Mesurer la marge brute et en déduire les produits/catégories les plus/moins rentables
# Par catégorie
SELECT products.productLine, SUM(priceEach - buyPrice) AS margeBrute_PL
FROM products
JOIN orderdetails
ON products.productCode = orderdetails.productCode
JOIN orders
ON orderdetails.orderNumber = orders.orderNumber
GROUP BY products.productLine
ORDER BY margeBrute_PL ASC;

##-- VENTES : Panier moyen : Mesurer le panier moyen des commandes.
SELECT AVG(prix_panier) AS panier_moyen
FROM (SELECT orderNumber, SUM(quantityOrdered * priceEach) AS prix_panier
FROM orderdetails
GROUP BY orderNumber) AS panier_total;

 ##-- VENTES : Panier moyen par ProductLine
 SELECT productLine, AVG(prix_panierPL) AS panier_moyenPL
FROM (SELECT productLine, SUM(quantityOrdered * priceEach) AS prix_panierPL, orderNumber
FROM orderdetails JOIN products ON products.productCode = orderdetails.productCode
GROUP BY productLine, orderNumber) AS panierPL_total
GROUP BY productLine
ORDER BY panier_moyenPL ASC;

##-- Ventes : Taux de retour des clients (repeat customers) : Mesurer la fidélité des clients en identifiant ceux qui passent plusieurs commandes.
SELECT customers.customerName, COUNT(orders.customerNumber) AS nb_commandes
FROM orders
JOIN customers ON customers.customerNumber = orders.customerNumber
GROUP BY customers.customerName
HAVING nb_commandes > 1
ORDER BY nb_commandes DESC;

##-- Taux d’évolution mensuel des ventes par catégorie : Mesurer la performance de chaque catégorie de produit dans le temps
WITH calcul_taux AS (
SELECT productLine, MONTH(orders.orderDate) AS month_date, YEAR(orders.orderDate) AS year_date,
((SUM(orderdetails.quantityOrdered) - LAG(SUM(orderdetails.quantityOrdered)) OVER (PARTITION BY productLine ORDER BY MONTH(orderDate), YEAR(orderDate))) *1.0
/ LAG(SUM(orderdetails.quantityOrdered)) OVER (PARTITION BY productLine ORDER BY MONTH(orderDate), YEAR(orderDate)) * 100)
AS taux_evolution
FROM orders
JOIN orderdetails ON orders.orderNumber = orderdetails.orderNumber
JOIN products ON orderdetails.productCode = products.productCode
GROUP BY productLine, MONTH(orderDate), YEAR(orderDate))

SELECT productLine, month_date, year_date, ROUND(taux_evolution, 2) AS evolution_mensuelle
FROM calcul_taux
ORDER BY year_date, month_date;

##-- FINANCES : Clients générant le plus/moins de revenus : Identifier les clients générant le plus de revenus pour mieux les fidéliser.

SELECT
  c.customerName,
  (SUM(od.quantityOrdered * (od.priceEach - buyPrice))) AS RevenuTotal
FROM customers c
INNER JOIN orders o ON c.customerNumber = o.customerNumber
INNER JOIN orderdetails od ON o.orderNumber = od.orderNumber
inner join products p on p.productCode = od.productCode
GROUP BY c.customerName
ORDER BY RevenuTotal DESC ;

##-- FINANCES : Taux de recouvrement des créances par client : Identifier les clients ayant un montant élevé de commandes non payées.
SELECT
  orders.customerNumber,
  SUM(quantityOrdered * priceEach) AS total_amount,
  p.paiments_par_clients,
  (SUM(quantityOrdered * priceEach) -  p.paiments_par_clients) AS defaut_paiement
FROM
  orderdetails
JOIN
  orders ON orders.orderNumber = orderdetails.orderNumber
JOIN (
  SELECT customerNumber, SUM(amount) AS paiments_par_clients
  FROM payments
  GROUP BY customerNumber
) p ON p.customerNumber = orders.customerNumber
GROUP BY
  orders.customerNumber, p.paiments_par_clients
ORDER BY defaut_paiement DESC;

# --Croissance des ventes par trimestre : Identifier les tendances saisonnières ou les opportunités de croissance.
SELECT YEAR(o.orderDate) AS annee,
    QUARTER(o.orderDate) AS trimestre,
    ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS total_ventes
FROM orders o
JOIN orderdetails od
    ON o.orderNumber = od.orderNumber
GROUP BY annee, trimestre
ORDER BY annee, trimestre;

#-- Taux de paiement par délai : Identifier combien de temps les clients mettent pour payer après une commande.
SELECT c.customerName,
ROUND(AVG(DATEDIFF(p.paymentDate, o.orderDate))) AS Delai_Moyen_payment
FROM customers c
INNER JOIN orders o ON c.customerNumber = o.customerNumber
INNER JOIN payments p ON c.customerNumber = p.customerNumber
WHERE DATEDIFF(p.paymentDate, o.orderDate) BETWEEN 0 AND 365
GROUP BY  c.customerNumber,  c.customerName
ORDER BY Delai_Moyen_payment DESC;

# Montant moyen des paiements + clients en dessous de la moyenne : Évaluer la capacité de paiement des clients.
WITH moyenne_commande_globale AS (
  SELECT ROUND(AVG(amount), 2) AS montant_moyen_global
  FROM payments
)
SELECT customers.customerName, ROUND(AVG(payments.amount),2) AS montant_moyen_client, moyenne_commande_globale.montant_moyen_global, ROUND(moyenne_commande_globale.montant_moyen_global - AVG(payments.amount), 2) AS diff
FROM payments
JOIN customers ON payments.customerNumber = customers.customerNumber
CROSS JOIN moyenne_commande_globale
GROUP BY customers.customerNumber, moyenne_commande_globale.montant_moyen_global
HAVING AVG(payments.amount) < (SELECT montant_moyen_global FROM moyenne_commande_globale)
ORDER BY montant_moyen_client DESC;

##-- RH : Performance des représentants commerciaux : Calculer le chiffre d’affaires généré par chaque employé chargé des ventes.

SELECT firstname, lastname, SUM(orderdetails.quantityOrdered * orderdetails.priceEach) AS chiffre_affaires
FROM employees
JOIN customers ON customers.salesRepEmployeeNumber = employees.employeeNumber
JOIN orders ON orders.customerNumber = customers.customerNumber
JOIN orderdetails ON orderdetails.orderNumber = orders.orderNumber
GROUP BY employees.firstname, employees.lastname;

##-- Performance des bureaux : Mesurer le chiffre d’affaires généré par chaque bureau.
SELECT o.officeCode AS code_bureau,
    o.city AS ville,
    o.country AS pays,
    ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS chiffre_affaires
FROM employees e
JOIN offices o
    ON e.officeCode = o.officeCode
JOIN customers c
    ON e.employeeNumber = c.salesRepEmployeeNumber
JOIN orders ord
    ON c.customerNumber = ord.customerNumber
JOIN orderdetails od
    ON ord.orderNumber = od.orderNumber
GROUP BY o.officeCode, o.city, o.country
ORDER BY chiffre_affaires DESC;

#-- Ratio commandes/paiements par représentant commercial : Identifier les écarts entre les commandes passées et les paiements reçus pour chaque représentant.
WITH total_paiements AS (
  SELECT customerNumber, SUM(amount) AS paiements_clients
  FROM payments
  GROUP BY customerNumber
),
total_commandes AS (
  SELECT orders.customerNumber, SUM(orderdetails.quantityOrdered * orderdetails.priceEach) AS commandes_clients
  FROM orders
  JOIN orderdetails ON orders.orderNumber = orderdetails.orderNumber
  GROUP BY orders.customerNumber)

SELECT
  employees.firstName,
  employees.lastName,
  employees.employeeNumber,
  SUM(commandes_clients) - SUM(paiements_clients) AS difference_commandes_paiements_recus
FROM employees
JOIN customers ON employees.employeeNumber = customers.salesRepEmployeeNumber
JOIN total_paiements ON total_paiements.customerNumber = customers.customerNumber
JOIN total_commandes ON total_commandes.customerNumber = customers.customerNumber
GROUP BY employees.firstName, employees.lastName, employees.employeeNumber;

##-- LOGISTIQUE : Stock des produits sous seuil critique : Identifier les produits dont le stock est faible pour éviter les ruptures.
#Seuil critique encore à définir
SELECT productName, quantityInStock, productLine, SUM(quantityOrdered)
FROM products JOIN orderdetails
ON orderdetails.productCode = products.productCode
GROUP BY productName, quantityInStock, productLine
HAVING (quantityInStock * 1.5) <= SUM(quantityOrdered)
ORDER BY quantityInStock ASC;

##-- LOGISTIQUE : Stock des produits inférieur à ce qui est commandé et qui n'ont pas été expédiés
SELECT productName, quantityInStock, productLine, SUM(quantityOrdered), status, comments
FROM products JOIN orderdetails
ON orderdetails.productCode = products.productCode
JOIN orders ON orders.orderNumber = orderdetails.orderNumber
WHERE status != "Shipped"
GROUP BY productName, quantityInStock, productLine, status, comments
HAVING (quantityInStock) <= SUM(quantityOrdered)
ORDER BY quantityInStock ASC;

##-- LOGISTIQUE : taux d'écoulement des stocks
WITH calcul_taux_ecoulement AS (
SELECT (SUM(quantityOrdered) / quantityInStock) * 100 * 1.0 AS taux_ecoulement, products.productName, orders.orderDate
FROM products RIGHT JOIN orderdetails ON products.productCode = orderdetails.productCode
LEFT JOIN orders ON orderdetails.orderNumber = orders.orderNumber
WHERE orders.orderDate > 2024-01-05
GROUP BY productName, quantityInStock, orders.orderDate)

SELECT orderdetails.productCode, products.productName, SUM(quantityOrdered), quantityInStock, orders.orderDate, requiredDate, taux_ecoulement, productLine
FROM orderdetails LEFT JOIN orders
ON orderdetails.orderNumber = orders.orderNumber
RIGHT JOIN products
ON orderdetails.productCode = products.productCode
RIGHT JOIN calcul_taux_ecoulement
ON calcul_taux_ecoulement.productName = products.productName
GROUP BY productName, orderdetails.productCode, orders.orderDate, requiredDate, taux_ecoulement, productLine, quantityInStock
ORDER BY requiredDate;

##-- LOGISTIQUE : Durée moyenne de traitement des commandes + commandes au-dessus de la moyenne de livraison : Mesurer l’efficacité opérationnelle en analysant le temps entre la date de commande et la date d’expédition.
WITH delay_table (average_delay) AS (SELECT AVG(DATEDIFF(shippedDate, orderDate))
FROM orders)
SELECT productLine, productName, orderDate, shippedDate,  ROUND(average_delay, 2) AS delai_moyen, ROUND((DATEDIFF(shippedDate, orderDate) -average_delay), 2) AS delay_compared_to_average
FROM orders
JOIN orderdetails ON orders.orderNumber = orderdetails.orderNumber
JOIN products ON orderdetails.productCode = products.productCode
JOIN delay_table
GROUP BY productLine, productName, orderDate, shippedDate, average_delay;

##-- LOGISTIQUE : Durée moyenne de traitement des commandes + commandes au-dessus de la moyenne de livraison : Mesurer l’efficacité opérationnelle en analysant le temps entre la date de commande et la date d’expédition
#Par ProductLine
WITH productLine_delay (average_PLdelay, productLine) AS (SELECT AVG(DATEDIFF(shippedDate, orderDate)) AS average_PLdelay, products.productLine
FROM orders JOIN orderdetails ON orders.orderNumber = orderdetails.orderNumber
JOIN products ON products.productCode = orderdetails.productCode
GROUP BY products.productLine)
SELECT products.productLine, productName, orderDate, shippedDate,  ROUND(average_PLdelay, 2) AS Delai_moyen_par_cat, ROUND((DATEDIFF(shippedDate, orderDate) -average_PLdelay), 2) AS delay_compared_to_PLaverage
FROM orders
JOIN orderdetails ON orders.orderNumber = orderdetails.orderNumber
JOIN products ON orderdetails.productCode = products.productCode
JOIN productLine_delay on productLine_delay.productLine = products.productLine
GROUP BY products.productLine, productName, orderDate, shippedDate, average_PLdelay;

##-- Taux de commandes livrées en retard : Identifier les problèmes logistiques et améliorer les délais de livraison.
SELECT *
FROM orders
WHERE shippedDate > requiredDate;

##-- Délai moyen de préparation des commandes
SELECT AVG(DATEDIFF(shippedDate, orderDate)) AS delai_prep
FROM orders
WHERE comments IS NULL AND shippedDate < requiredDate
;

SELECT AVG(datediff(requiredDate, shippedDate)) AS delai_expedition
FROM orders
WHERE comments IS null;
##-- LOGISTIQUE : Taux de commandes livrées en retard : Identifier les problèmes logistiques et améliorer les délais de livraison.
SELECT DISTINCT orders.orderNumber, orders.orderDate, orders.requiredDate, orders.shippedDate, orders.status, orders.comments, orders.customerNumber, offices.country
FROM orders
JOIN customers ON orders.customerNumber = customers.customerNumber
JOIN employees ON salesRepEmployeeNumber = employees.employeeNumber
JOIN offices ON offices.officeCode = employees.officeCode
WHERE datediff(requiredDate, shippedDate) > (SELECT AVG(datediff(requiredDate, shippedDate)) AS delai_expedition
FROM orders
WHERE comments IS null) AND datediff(shippedDate, orderDate) > (SELECT AVG(DATEDIFF(shippedDate, orderDate)) AS delai_prep
FROM orders
WHERE comments IS NULL);

