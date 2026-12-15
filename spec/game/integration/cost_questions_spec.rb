# frozen_string_literal: true

require "spec_helper"

# Costs that need something chosen are asked as questions (Costs::Protocol), so an action built by
# Game#legal_actions can be paid without a pay_* call per cost class.
RSpec.describe "Cost questions (Costs::Protocol)" do
  include_context "two player game"

  let(:game) { Magic::Game.new(enforce_priority: true) }

  before { go_to_main_phase! }

  def ability_of(permanent, ability_class)
    permanent.activated_abilities.find { _1.is_a?(ability_class) }
  end

  describe "a discard cost on an activated ability (Psychic Frog)" do
    let!(:frog) { ResolvePermanent("Psychic Frog", owner: p1) }
    let(:island) { Card("Island", owner: p1) }
    let(:action) do
      Magic::Actions::ActivateAbility.new(game:, player: p1, ability: ability_of(frog, Magic::Cards::PsychicFrog::GrowAbility))
    end

    it "asks which card to discard, then pays it" do
      p1.hand.add(island)

      question = action.next_question
      expect(question).to be_a(Magic::Questions::PickOne)
      expect(question.id).to eq([:cost, 0])
      expect(question.options).to include(island)

      action.answer!(question, island)
      expect(action.next_question).to be_nil

      action.complete_preparation!
      game.take_action(action)

      expect(p1.graveyard.cards).to include(island)
      game.stack.resolve!
      expect(frog.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
    end

    it "is not offered by legal_actions when the hand is empty" do
      p1.hand.cards.dup.each { |card| p1.hand.remove(card) }

      offered = game.legal_actions(p1).compact.select { _1.is_a?(Magic::Actions::ActivateAbility) && _1.ability.source == frog }
      expect(offered.map { _1.ability.class }).not_to include(Magic::Cards::PsychicFrog::GrowAbility)
    end
  end

  describe "an exile-from-graveyard cost (Psychic Frog)" do
    let!(:frog) { ResolvePermanent("Psychic Frog", owner: p1) }
    let(:cards) { Array.new(4) { Card("Island", owner: p1) } }
    let(:action) do
      Magic::Actions::ActivateAbility.new(game:, player: p1, ability: ability_of(frog, Magic::Cards::PsychicFrog::FlyingAbility))
    end

    before { cards.each { p1.graveyard.add(_1) } }

    it "asks for exactly three graveyard cards" do
      question = action.next_question
      expect(question).to be_a(Magic::Questions::PickMany)
      expect([question.min, question.max]).to eq([3, 3])

      expect { action.answer!(question, cards.first(2)) }.to raise_error(Magic::InvalidAnswer, /expected 3 options/)

      action.answer!(question, cards.first(3))
      action.complete_preparation!

      expect(cards.first(3).map(&:zone)).to all(be_exile)
      expect(p1.graveyard.cards).to include(cards.last)
    end
  end

  describe "an additional sacrifice cost on a spell (Village Rites)" do
    let(:rites) { Card("Village Rites", owner: p1) }
    let!(:farmer) { ResolvePermanent("Wary Farmer", owner: p1) }
    let(:cast) { Magic::Actions::Cast.new(game:, player: p1, card: rites) }

    before do
      p1.hand.add(rites)
      p1.add_mana(black: 1)
    end

    it "asks what to sacrifice before the mana" do
      expect(cast.next_question.id).to eq([:additional_cost, 0])
      expect(cast.next_question.options).to eq([farmer])

      cast.answer!(cast.next_question, farmer)
      expect(cast.next_question.id).to eq(:mana)
      cast.answer!(cast.next_question, :auto)
      cast.complete_preparation!

      expect { game.take_action(cast) }.to change { p1.hand.count }.by(-1)
      expect(farmer.zone).to be_nil
      expect { game.stack.resolve! }.to change { p1.hand.count }.by(2)
    end

    it "isn't castable with nothing to sacrifice" do
      farmer.sacrifice!

      expect(cast.can_perform?).to be(false)
    end
  end

  describe "an optional sacrifice kicker (Primal Growth)" do
    let(:growth) { Card("Primal Growth", owner: p1) }
    let!(:farmer) { ResolvePermanent("Wary Farmer", owner: p1) }
    let(:cast) { Magic::Actions::Cast.new(game:, player: p1, card: growth) }

    before do
      p1.hand.add(growth)
      p1.add_mana(green: 3)
    end

    it "asks whether to kick it, then what to sacrifice" do
      expect(cast.next_question).to be_a(Magic::Questions::YesNo)
      cast.answer!(cast.next_question, true)

      expect(cast.next_question.id).to eq(:kicker_payment)
      expect(cast.next_question.options).to eq([farmer])
      cast.answer!(cast.next_question, farmer)

      expect(cast.next_question.id).to eq(:mana)
      expect(growth.kicker_cost).to be_paid
      expect(farmer.zone).to be_nil
    end

    it "asks nothing more when it isn't kicked" do
      cast.answer!(cast.next_question, false)

      expect(cast.next_question.id).to eq(:mana)
      expect(growth.kicker_cost).not_to be_paid
      expect(farmer.zone).to be_battlefield
    end
  end

  describe "a cost whose answer leads to another question (forage)" do
    let(:cost) { Magic::Costs::Forage.new(p1) }
    let(:cards) { Array.new(3) { Card("Island", owner: p1) } }

    before { cards.each { p1.graveyard.add(_1) } }

    it "asks Food or graveyard, then which three cards" do
      first = cost.question(p1, id: [:cost, 0])
      expect(first.options).to eq([Magic::Costs::Protocol::Forage::EXILE_FROM_GRAVEYARD])

      cost.pay_answer(p1, Magic::Costs::Protocol::Forage::EXILE_FROM_GRAVEYARD)
      expect(cost).to be_awaiting_answer

      second = cost.question(p1, id: [:cost, 0])
      expect(second.id).to eq([:cost, 0, :cards])
      expect(second.min).to eq(3)

      cost.pay_answer(p1, cards)
      expect(cost).not_to be_awaiting_answer
      expect(cards.map(&:zone)).to all(be_exile)
    end
  end

  it "lets FirstLegalAgent answer a cost question the way GameRunner#prepare! asks it" do
    frog = ResolvePermanent("Psychic Frog", owner: p1)
    island = Card("Island", owner: p1)
    p1.hand.add(island)
    action = Magic::Actions::ActivateAbility.new(game:, player: p1, ability: ability_of(frog, Magic::Cards::PsychicFrog::GrowAbility))
    agent = Magic::Agents::FirstLegalAgent.new

    while (question = action.next_question)
      action.answer!(question, agent.answer(game, question))
    end
    action.complete_preparation!
    game.take_action(action)

    expect(p1.graveyard.cards.size).to eq(1)
  end
end
