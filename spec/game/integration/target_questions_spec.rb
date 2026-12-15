# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Target questions (Gap 1: multi-target spells and abilities)" do
  include_context "two player game"

  let(:game) { Magic::Game.new(enforce_priority: true) }

  before { go_to_main_phase! }

  def cast_of(card, **args)
    p1.hand.add(card)
    Magic::Actions::Cast.new(game: game, player: p1, card: card, **args)
  end

  def answer_all!(action, answers)
    answers.each { |answer| action.answer!(action.next_question, answer) }
  end

  describe "a spell with two target slots (Quarrel)" do
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
    let!(:ogre) { ResolvePermanent("Onakke Ogre", owner: p2) }
    let(:cast) { cast_of(Card("Quarrel", owner: p1)) }

    it "asks one question per slot, with only that slot's legal targets, then the mana" do
      expect(cast.open_questions.map(&:id)).to eq([[:target, 0], [:target, 1]])
      expect(cast.next_question).to be_a(Magic::Questions::PickOne)
      expect(cast.next_question.options).to eq([bears])

      cast.answer!(cast.next_question, bears)
      expect(cast.next_question.options).to eq([ogre])
      cast.answer!(cast.next_question, ogre)

      expect(cast.targets).to eq([bears, ogre])
      expect(cast.next_question.id).to eq(:mana)
    end

    it "plays through GameRunner with a ScriptedAgent" do
      p1.add_mana(green: 2)
      p1.agent = Magic::Agents::ScriptedAgent.new(answers: [cast, [bears], [ogre]])
      p2.agent = Magic::Agents::FirstLegalAgent.new

      expect { Magic::GameRunner.new(game: game, max_actions: 1).call }.to raise_error(Magic::GameRunner::NotFinished)

      expect(game.stack.first.targets).to eq([bears, ogre])
    end
  end

  describe "distinct targets with a whole-set rule (Run Away Together)" do
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
    let!(:farmer) { ResolvePermanent("Wary Farmer", owner: p1) }
    let!(:ogre) { ResolvePermanent("Onakke Ogre", owner: p2) }
    let(:cast) { cast_of(Card("Run Away Together", owner: p1)) }

    it "leaves an earlier slot's answer out of later slots" do
      cast.answer!(cast.next_question, bears)

      expect(cast.next_question.options).to contain_exactly(farmer, ogre)
    end

    it "asks every slot again when targets_legal? rejects the set" do
      cast.answer!(cast.next_question, bears)

      expect { cast.answer!(cast.next_question, farmer) }.to raise_error(Magic::InvalidAnswer, /Invalid targets for Run Away Together/)

      expect(cast.next_question.id).to eq([:target, 0])
      expect(cast.next_question.options).to contain_exactly(bears, farmer, ogre)
      answer_all!(cast, [bears, ogre])
      expect(cast.targets).to eq([bears, ogre])
    end
  end

  describe "an optional slot (Conduct Electricity's \"up to one target creature token\")" do
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
    let(:cast) { cast_of(Card("Conduct Electricity", owner: p1)) }

    it "asks a PickMany of zero to one, and leaves the target out when none is chosen" do
      cast.answer!(cast.next_question, bears)

      slot = cast.next_question
      expect(slot).to be_a(Magic::Questions::PickMany)
      expect([slot.min, slot.max]).to eq([0, 1])
      expect(slot.options).to be_empty

      cast.answer!(slot, [])
      expect(cast.targets).to eq([bears])
      expect(cast.next_question.id).to eq(:mana)
    end
  end

  describe "X target creatures (Thrive)" do
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
    let!(:ogre) { ResolvePermanent("Onakke Ogre", owner: p2) }
    let(:cast) { cast_of(Card("Thrive", owner: p1), value_for_x: 2) }

    it "asks for exactly X different targets" do
      question = cast.next_question
      expect(question).to be_a(Magic::Questions::PickMany)
      expect([question.id, question.min, question.max, question.distinct?]).to eq([:targets, 2, 2, true])

      expect { cast.answer!(question, [bears]) }.to raise_error(Magic::InvalidAnswer, /expected 2 options/)
      cast.answer!(question, [bears, ogre])
      expect(cast.targets).to eq([bears, ogre])
    end
  end

  describe "an ability that divides damage (Mogg Mob)" do
    let!(:mob) { ResolvePermanent("Mogg Mob", owner: p1) }
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
    let(:action) do
      game.legal_actions(p1).find { |a| a.is_a?(Magic::Actions::ActivateAbility) && a.ability.source == mob }
    end

    it "asks for 1 to 3 targets, then how to divide the damage" do
      question = action.next_question
      expect([question.id, question.min, question.max]).to eq([:targets, 1, 3])
      expect(question.options).to include(bears, p2, p1)
      expect(question.options).not_to include(mob)

      action.answer!(question, [bears, p2])
      distribute = action.next_question
      expect(distribute).to be_a(Magic::Questions::Distribute)
      expect([distribute.total, distribute.options]).to eq([3, [bears, p2]])

      expect { action.answer!(distribute, { bears => 3 }) }.to raise_error(Magic::InvalidAnswer, /needs at least 1/)
      action.answer!(distribute, { bears => 2, p2 => 1 })

      expect(action.next_question).to be_nil
      action.complete_preparation!
      game.take_action(action)
      game.stack.resolve!

      expect(bears.damage).to eq(2)
      expect(p2.life).to eq(19)
    end

    it "doesn't ask for a division when there is only one way to divide" do
      action.answer!(action.next_question, [bears, p2, p1])

      expect(action.next_question).to be_nil
    end
  end
end
