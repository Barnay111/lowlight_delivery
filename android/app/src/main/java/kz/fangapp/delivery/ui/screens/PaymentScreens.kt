package kz.fangapp.delivery.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kz.fangapp.delivery.data.model.SavedCard
import kz.fangapp.delivery.data.state.LocalizationManager
import kz.fangapp.delivery.data.state.SavedCardsManager
import kz.fangapp.delivery.data.state.tr
import kz.fangapp.delivery.ui.theme.*
import java.util.Calendar

/** Profile → Payment methods: saved cards, add and delete */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PaymentMethodsScreen(onBack: () -> Unit) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var showAddCard by remember { mutableStateOf(false) }
    var cardToDelete by remember { mutableStateOf<SavedCard?>(null) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(tr("payment_methods"), fontWeight = FontWeight.Bold, fontSize = 18.sp) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.Default.ArrowBack, contentDescription = null, tint = TextDark) }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = BackgroundLight)
            )
        },
        containerColor = BackgroundLight
    ) { padding ->
        LazyColumn(
            modifier = Modifier.fillMaxSize().padding(padding),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Card(
                    shape = RoundedCornerShape(18.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
                ) {
                    Column {
                        SavedCardsManager.cards.forEach { card ->
                            SavedCardRow(
                                card = card,
                                isSelected = SavedCardsManager.selected?.id == card.id,
                                onSelect = { SavedCardsManager.select(card) },
                                onDelete = { cardToDelete = card }
                            )
                            HorizontalDivider(color = DividerGray, thickness = 0.8.dp)
                        }
                        AddCardRow { showAddCard = true }
                    }
                }
            }
            item {
                Text(
                    text = tr("payment_cards_hint"),
                    fontSize = 13.sp,
                    color = TextGray,
                    modifier = Modifier.padding(horizontal = 4.dp)
                )
            }
        }
    }

    if (showAddCard) AddCardDialog(onDismiss = { showAddCard = false })

    cardToDelete?.let { card ->
        AlertDialog(
            onDismissRequest = { cardToDelete = null },
            title = { Text(tr("delete_card")) },
            text = { Text(card.maskedTitle) },
            confirmButton = {
                TextButton(onClick = {
                    SavedCardsManager.remove(card)
                    cardToDelete = null
                }) { Text(tr("delete_card"), color = Color.Red) }
            },
            dismissButton = {
                TextButton(onClick = { cardToDelete = null }) { Text(tr("cancel"), color = TextDark) }
            }
        )
    }
}

@Composable
fun CardBrandBadge(brand: SavedCard.Brand) {
    val color = when (brand) {
        SavedCard.Brand.VISA -> Color(0xFF1A1F71)
        SavedCard.Brand.MASTERCARD -> Color(0xFFEB001B)
        SavedCard.Brand.MIR -> Color(0xFF0F754E)
        SavedCard.Brand.UNIONPAY -> Color(0xFF00447C)
        SavedCard.Brand.AMEX -> Color(0xFF2E77BC)
        SavedCard.Brand.OTHER -> TextGray
    }
    Box(
        modifier = Modifier
            .size(width = 46.dp, height = 32.dp)
            .clip(RoundedCornerShape(6.dp))
            .background(color),
        contentAlignment = Alignment.Center
    ) {
        if (brand == SavedCard.Brand.OTHER) {
            Icon(Icons.Default.CreditCard, contentDescription = null, tint = Color.White, modifier = Modifier.size(18.dp))
        } else {
            Text(text = brand.title, fontSize = 9.sp, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 1)
        }
    }
}

@Composable
fun SavedCardRow(
    card: SavedCard,
    isSelected: Boolean,
    onSelect: () -> Unit,
    onDelete: (() -> Unit)? = null,
    horizontalPadding: androidx.compose.ui.unit.Dp = 16.dp
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onSelect() }
            .padding(horizontal = horizontalPadding, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        CardBrandBadge(card.brand)
        Spacer(modifier = Modifier.width(14.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(text = card.maskedTitle, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
            Text(text = "${tr("card_expires")} ${card.expiry}", fontSize = 12.sp, color = TextGray)
        }
        RadioButton(
            selected = isSelected,
            onClick = onSelect,
            colors = RadioButtonDefaults.colors(selectedColor = PrimaryOrange)
        )
        if (onDelete != null) {
            IconButton(onClick = onDelete) {
                Icon(Icons.Default.DeleteOutline, contentDescription = tr("delete_card"), tint = TextGray)
            }
        }
    }
}

@Composable
fun AddCardRow(horizontalPadding: androidx.compose.ui.unit.Dp = 16.dp, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onClick() }
            .padding(horizontal = horizontalPadding, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(width = 46.dp, height = 32.dp)
                .clip(RoundedCornerShape(6.dp))
                .background(PrimaryOrangeLight),
            contentAlignment = Alignment.Center
        ) {
            Icon(Icons.Default.Add, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(20.dp))
        }
        Spacer(modifier = Modifier.width(14.dp))
        Text(text = tr("add_card"), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = PrimaryOrange)
    }
}

// Add card form

object CardInput {
    fun formatNumber(input: String): String =
        input.filter { it.isDigit() }.take(19).chunked(4).joinToString(" ")

    fun formatExpiry(input: String): String {
        val d = input.filter { it.isDigit() }.take(4)
        return if (d.length > 2) "${d.take(2)}/${d.drop(2)}" else d
    }

    fun luhn(digits: String): Boolean {
        var sum = 0
        digits.reversed().forEachIndexed { i, c ->
            var n = c.digitToInt()
            if (i % 2 == 1) {
                n *= 2
                if (n > 9) n -= 9
            }
            sum += n
        }
        return digits.isNotEmpty() && sum % 10 == 0
    }

    fun expiryValid(expiry: String): Boolean {
        val d = expiry.filter { it.isDigit() }
        if (d.length != 4) return false
        val month = d.take(2).toInt()
        val year = 2000 + d.drop(2).toInt()
        if (month !in 1..12) return false
        val now = Calendar.getInstance()
        val curYear = now.get(Calendar.YEAR)
        val curMonth = now.get(Calendar.MONTH) + 1
        return (year > curYear || (year == curYear && month >= curMonth)) && year <= curYear + 20
    }
}

@Composable
fun AddCardDialog(onDismiss: () -> Unit, onSaved: (SavedCard) -> Unit = {}) {
    var number by remember { mutableStateOf(TextFieldValue("")) }
    var expiry by remember { mutableStateOf(TextFieldValue("")) }
    var cvv by remember { mutableStateOf("") }
    var holder by remember { mutableStateOf("") }

    val digits = number.text.filter { it.isDigit() }
    val numberValid = digits.length in 13..19 && CardInput.luhn(digits)
    val expiryValid = CardInput.expiryValid(expiry.text)
    val cvvValid = cvv.length in 3..4
    val canSave = numberValid && expiryValid && cvvValid
    val brand = SavedCard.Brand.detect(digits)

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Card(
            modifier = Modifier.fillMaxWidth().padding(20.dp),
            shape = RoundedCornerShape(22.dp),
            colors = CardDefaults.cardColors(containerColor = CardWhite)
        ) {
            Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(text = tr("add_card"), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = TextDark)

                OutlinedTextField(
                    value = number,
                    onValueChange = {
                        val f = CardInput.formatNumber(it.text)
                        number = TextFieldValue(f, TextRange(f.length))
                    },
                    label = { Text(tr("card_number")) },
                    leadingIcon = { if (digits.isNotEmpty()) CardBrandBadge(brand) else Icon(Icons.Default.CreditCard, null) },
                    isError = digits.length >= 13 && !numberValid,
                    supportingText = if (digits.length >= 13 && !numberValid) {
                        { Text(tr("card_invalid_number")) }
                    } else null,
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    modifier = Modifier.fillMaxWidth()
                )

                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    OutlinedTextField(
                        value = expiry,
                        onValueChange = {
                            val f = CardInput.formatExpiry(it.text)
                            expiry = TextFieldValue(f, TextRange(f.length))
                        },
                        label = { Text(tr("card_expiry_placeholder")) },
                        isError = expiry.text.length == 5 && !expiryValid,
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.weight(1f)
                    )
                    OutlinedTextField(
                        value = cvv,
                        onValueChange = { cvv = it.filter { c -> c.isDigit() }.take(4) },
                        label = { Text("CVV") },
                        singleLine = true,
                        visualTransformation = PasswordVisualTransformation(),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                        modifier = Modifier.weight(1f)
                    )
                }
                if (expiry.text.length == 5 && !expiryValid) {
                    Text(text = tr("card_invalid_expiry"), fontSize = 12.sp, color = MaterialTheme.colorScheme.error)
                }

                OutlinedTextField(
                    value = holder,
                    onValueChange = { holder = it.take(40) },
                    label = { Text(tr("card_holder")) },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters),
                    modifier = Modifier.fillMaxWidth()
                )

                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.Lock, contentDescription = null, tint = TextGray, modifier = Modifier.size(14.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(text = tr("card_security_note"), fontSize = 12.sp, color = TextGray)
                }

                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    OutlinedButton(onClick = onDismiss, shape = CircleShape, modifier = Modifier.weight(1f)) {
                        Text(tr("cancel"), color = TextDark)
                    }
                    Button(
                        onClick = {
                            // TODO: send number/expiry/CVV to the payment provider (tokenization) and store its token.
                            // Only masked data is kept on the device; the CVV is never stored.
                            val card = SavedCard(
                                brand = brand,
                                last4 = digits.takeLast(4),
                                expiry = expiry.text,
                                holder = holder.trim().uppercase()
                            )
                            SavedCardsManager.add(card)
                            onSaved(card)
                            onDismiss()
                        },
                        enabled = canSave,
                        shape = CircleShape,
                        colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange),
                        modifier = Modifier.weight(1f)
                    ) {
                        Text(tr("save"), color = Color.White, fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
    }
}
