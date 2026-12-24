import 'package:equatable/equatable.dart';

class AdminTopup extends Equatable {
  const AdminTopup({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.amountPiasters,
    required this.status,
    this.senderWalletNumber,
    this.transactionReference,
    this.receiptPath,
    required this.createdAt,
  });
  final String id;
  final String restaurantId;
  final String restaurantName;
  final int amountPiasters;
  final String status;
  final String? senderWalletNumber;
  final String? transactionReference;
  final String? receiptPath;
  final DateTime createdAt;
  @override
  List<Object?> get props => [id, status, amountPiasters];
}

class AdminOffer extends Equatable {
  const AdminOffer({
    required this.id,
    required this.restaurantName,
    required this.title,
    required this.description,
    required this.status,
  });
  final String id;
  final String restaurantName;
  final String title;
  final String description;
  final String status;
  @override
  List<Object?> get props => [id, status];
}

class AdminComplaint extends Equatable {
  const AdminComplaint({
    required this.id,
    required this.subject,
    required this.details,
    required this.status,
    this.orderId,
  });
  final String id;
  final String subject;
  final String details;
  final String status;
  final String? orderId;
  @override
  List<Object?> get props => [id, status];
}

class AdminReview extends Equatable {
  const AdminReview({
    required this.id,
    required this.rating,
    required this.comment,
    required this.isHidden,
  });
  final String id;
  final int rating;
  final String comment;
  final bool isHidden;
  @override
  List<Object?> get props => [id, isHidden];
}

class AdminDeletionRequest extends Equatable {
  const AdminDeletionRequest({
    required this.id,
    required this.userId,
    required this.status,
    this.reason,
  });
  final String id;
  final String userId;
  final String status;
  final String? reason;
  @override
  List<Object?> get props => [id, status];
}

class AdminOperations extends Equatable {
  const AdminOperations({
    this.topups = const [],
    this.offers = const [],
    this.complaints = const [],
    this.reviews = const [],
    this.deletionRequests = const [],
  });
  final List<AdminTopup> topups;
  final List<AdminOffer> offers;
  final List<AdminComplaint> complaints;
  final List<AdminReview> reviews;
  final List<AdminDeletionRequest> deletionRequests;
  @override
  List<Object?> get props => [
    topups,
    offers,
    complaints,
    reviews,
    deletionRequests,
  ];
}
