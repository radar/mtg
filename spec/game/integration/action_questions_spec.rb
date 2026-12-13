# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Action questions (Magic::Question)" do
  include_context "two player game"

  let(:game) { Magic::Game.new(enforce_priority: true) }

  before { go_to_main_phase! }

  def answer_all!(action, answers)
    answers.each { |answer| action.answer!(action.next_question, answer) }
  end

  describe "a single-target spell" do
    let(:shock) { Card("Shock", owner: p1) }
    let!(:farmer) { ResolvePermanent("Wary Farmer", owner: p2) }
    let(:cast) { Magic::Actions::Cast.new(game: game, player: p1, card: shock) }

    before do
      p1.hand.add(shock)
      p1.add_mana(red: 1)
    end

    it "asks for the target, then the mana" do
      expect(cast.next_question).to be_a(Magic::Questions::PickOne)
      expect(cast.next_question.id).to eq(:target)
      expect(cast.next_question.options).to include(farmer, p2)

      cast.answer!(cast.next_question, farmer)

      expect(cast.next_question).to be_a(Magic::Questions::ManaPayment)
      expect(cast.next_question.cost).to eq(red: 1)

      cast.answer!(cast.next_question, :auto)

      expect(cast.next_question).to be_nil
      expect(cast.targets).to eq([farmer])

      game.take_action(cast)
      expect(p1.mana_pool.values.sum).to eq(0)
    end

    it "pays an explicit mana payment" do
      answer_all!(cast, [farmer, { red: 1 }])

      expect(cast.open_questions).to be_empty
      game.take_action(cast)
      expect(p1.mana_pool.values.sum).to eq(0)
    end

    it "rejects an answer that isn't one of the options, and asks the same question again" do
      expect { cast.answer!(cast.next_question, shock) }
        .to raise_error(Magic::InvalidAnswer, /answer to :target: .* is not one of the options/)

      expect(cast.next_question.id).to eq(:target)
    end

    it "rejects an answer to a question the action isn't asking" do
      mana = Magic::Questions::ManaPayment.new(id: :mana, cost: { red: 1 })

      expect { cast.answer!(mana, :auto) }
        .to raise_error(Magic::InvalidAnswer, /this action is asking :target/) { |error| expect(error.question).to eq(mana) }
    end

    it "turns a payment the cost refuses into an InvalidAnswer" do
      p1.mana_pool.clear
      cast.answer!(cast.next_question, farmer)

      expect { cast.answer!(cast.next_question, :auto) }.to raise_error(Magic::InvalidAnswer, /answer to :mana/)
    end
  end

  describe "a modal \"choose two\" spell" do
    let(:command) { Card("Brigids Command", owner: p1) }
    let(:modes) { Magic::Cards::BrigidsCommand }
    let!(:farmer) { ResolvePermanent("Wary Farmer", owner: p1) }
    let(:cast) { Magic::Actions::Cast.new(game: game, player: p1, card: command) }

    before do
      p1.hand.add(command)
      p1.add_mana(green: 2, white: 1)
    end

    it "asks for the modes, then each chosen mode's target, then the mana" do
      modes_question = cast.next_question
      expect(modes_question).to be_a(Magic::Questions::PickMany)
      expect([modes_question.min, modes_question.max]).to eq([2, 2])

      cast.answer!(modes_question, [modes::Pump, modes::CopyKithkin])

      expect(cast.open_questions.map(&:id)).to eq([[:mode_target, 0], [:mode_target, 1]])
      answer_all!(cast, [farmer, farmer])
      expect(cast.next_question.id).to eq(:mana)
    end

    it "rejects one mode when it needs two" do
      expect { cast.answer!(cast.next_question, [modes::Pump]) }.to raise_error(Magic::InvalidAnswer, /expected 2 options, got 1/)
    end
  end

  describe "an activated ability" do
    let!(:forest) { ResolvePermanent("Forest", owner: p1) }

    it "asks nothing for a plain {T}: Add {G}, and pays the {T} when preparation completes" do
      action = game.legal_actions(p1).find { |a| a.is_a?(Magic::Actions::ActivateManaAbility) && a.ability.source == forest }

      expect(action.open_questions).to be_empty
      action.complete_preparation!
      expect(forest).to be_tapped
    end
  end

  describe "GameRunner#prepare!" do
    let(:shock) { Card("Shock", owner: p1) }
    let!(:farmer) { ResolvePermanent("Wary Farmer", owner: p2) }

    before do
      p1.hand.add(shock)
      p1.add_mana(red: 1)
    end

    it "asks the agent each question in turn through Agent#answer" do
      asked = []
      recorder = Class.new(Magic::Agents::FirstLegalAgent) do
        define_method(:choose_action) { |_game, legal| legal.find { _1.is_a?(Magic::Actions::Cast) && _1.card.name == "Shock" } }
        define_method(:answer) do |game, question|
          asked << question.id
          question.id == :target ? question.options.find { _1 == game.battlefield.creatures.first } : super(game, question)
        end
      end
      p1.agent = recorder.new
      p2.agent = Magic::Agents::FirstLegalAgent.new

      expect { Magic::GameRunner.new(game: game, max_actions: 1).call }.to raise_error(Magic::GameRunner::NotFinished)

      expect(asked).to eq(%i[target mana])
      expect(game.stack.first.targets).to eq([farmer])
    end
  end
end
