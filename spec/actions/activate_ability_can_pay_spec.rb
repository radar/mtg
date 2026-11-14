# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser/card_parser_helpers"

# `ActivateAbility#can_be_activated?(player)` asks every cost `can_pay?(player)`: each cost class must take the player
# (Discard and DiscardCards took no argument; the sacrifice, self-exile and self-return costs had no `can_pay?`).
RSpec.describe Magic::Actions::ActivateAbility, "#can_be_activated?" do
  include CardParserHelpers
  include_context "two player game"

  def action_for(text, name)
    load_card(text)
    permanent = ResolvePermanent(name, owner: p1)
    p1.prepare_activate_ability(ability: permanent.activated_abilities.first)
  end

  it "asks a discard cost whether there is a card to discard" do
    action = action_for("Parsed Discarder {2}\nArtifact\nDiscard a card: You gain 1 life.\n", "Parsed Discarder")
    p1.hand.cards.dup.each { p1.hand.remove(_1) }
    expect(action.can_be_activated?(p1)).to eq(false)

    p1.hand.add(Card("Grizzly Bears", owner: p1))
    expect(action.can_be_activated?(p1)).to eq(true)
  end

  it "asks a typed discard cost for a card of that type" do
    action = action_for("Parsed Land Discarder {2}\nArtifact\nDiscard a land card: You gain 1 life.\n", "Parsed Land Discarder")
    p1.hand.cards.dup.each { p1.hand.remove(_1) }
    p1.hand.add(Card("Grizzly Bears", owner: p1))
    expect(action.can_be_activated?(p1)).to eq(false)
  end

  it "asks a discard-N cost whether the hand is big enough" do
    cost = Magic::Costs::DiscardCards.new(p1, 2)
    p1.hand.cards.dup.each { p1.hand.remove(_1) }
    p1.hand.add(Card("Grizzly Bears", owner: p1))
    expect(cost.can_pay?(p1)).to eq(false)
    expect(cost.can_pay?).to eq(false)
  end

  it "asks a sacrifice cost whether there is something to sacrifice" do
    action = action_for("Parsed Altar {2}\nArtifact\nSacrifice a creature: You gain 1 life.\n", "Parsed Altar")
    expect(action.can_be_activated?(p1)).to eq(false)
  end

  it "can always pay Sacrifice ~, Exile ~ and Return ~ to its owner's hand" do
    { "Sacrifice" => "Parsed Self Sacrificer", "Exile" => "Parsed Self Exiler" }.each do |verb, name|
      action = action_for("#{name} {2}\nArtifact\n#{verb} ~: You gain 1 life.\n", name)
      expect(action.can_be_activated?(p1)).to eq(true)
    end
    action = action_for("Parsed Self Bounce {2}\nArtifact\nReturn ~ to its owner's hand: You gain 1 life.\n", "Parsed Self Bounce")
    expect(action.can_be_activated?(p1)).to eq(true)
  end
end
