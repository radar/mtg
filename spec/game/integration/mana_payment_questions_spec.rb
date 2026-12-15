# frozen_string_literal: true

require "spec_helper"

# Gap 3 of docs/engine_gaps_plan.md: X is a question, and a mana payment can be chosen (which colour pays generic,
# which side of a hybrid symbol, life for {B}) and can tap mana sources as it pays (rule 601.2g).
RSpec.describe "Choosing X and paying mana through the runner" do
  include_context "two player game"

  let(:game) { Magic::Game.new(enforce_priority: true) }

  def run_one_action(agent)
    p1.agent = agent
    expect { Magic::GameRunner.new(game: game, max_actions: 1).call }
      .to raise_error(Magic::GameRunner::NotFinished)
  end

  def cast_candidate(card)
    game.legal_actions(p1).find { |action| action.is_a?(Magic::Actions::Cast) && action.card == card }
  end

  before { go_to_main_phase! }

  describe "an X spell" do
    let(:meltdown) { Card("Meltdown", owner: p1) }

    before { p1.hand.add(meltdown) }

    it "asks for X before anything else, up to what the player could spend" do
      p1.add_mana(red: 3)
      cast = cast_candidate(meltdown)

      expect(cast.next_question).to be_a(Magic::Questions::Number)
      expect(cast.next_question.id).to eq(:x)
      expect(cast.next_question.max).to eq(2)
    end

    it "counts untapped mana sources towards the most X can be" do
      3.times { ResolvePermanent("Mountain", owner: p1) }
      p1.add_mana(red: 1)

      expect(cast_candidate(meltdown).next_question.max).to eq(3)
    end

    it "casts it with the X the agent chose, and pays X automatically" do
      p1.add_mana(red: 3)
      cast = cast_candidate(meltdown)
      run_one_action(Magic::Agents::ScriptedAgent.new(answers: [cast, 2]))

      expect(cast.value_for_x).to eq(2)
      expect(game.stack.map(&:card)).to include(meltdown)
      expect(p1.mana_pool.values.sum).to eq(0)
    end

    it "rejects an X larger than the player could pay for" do
      p1.add_mana(red: 3)
      cast = cast_candidate(meltdown)

      expect { cast.answer!(cast.next_question, 3) }.to raise_error(Magic::InvalidAnswer, /at most 2/)
    end

    it "rejects paying an X the floating mana doesn't cover" do
      ResolvePermanent("Mountain", owner: p1)
      p1.add_mana(red: 1)
      cast = cast_candidate(meltdown)
      cast.answer!(cast.next_question, 1)

      expect { cast.answer!(cast.next_question, :auto) }.to raise_error(Magic::InvalidAnswer, /cannot pay/)
    end

    context "with mana sources to tap while paying" do
      let!(:mountains) { Array.new(3) { ResolvePermanent("Mountain", owner: p1) } }

      before { p1.add_mana(red: 1) }

      it "taps exactly the named lands, then pays" do
        cast = cast_candidate(meltdown)
        agent = Magic::Agents::ScriptedAgent.new(answers: [cast, 2], payments: [{ tap: mountains.first(2) }])
        run_one_action(agent)

        expect(mountains.first(2)).to all(be_tapped)
        expect(mountains.last).to be_untapped
        expect(game.stack.map(&:card)).to include(meltdown)
        expect(p1.mana_pool.values.sum).to eq(0)
      end

      it "offers the untapped sources as the payment's options" do
        cast = cast_candidate(meltdown)
        cast.answer!(cast.next_question, 1)

        expect(cast.next_question.options).to match_array(mountains)
      end

      it "taps nothing when one of the named sources can't be tapped" do
        mountains.last.tap!
        cast = cast_candidate(meltdown)
        cast.answer!(cast.next_question, 2)

        expect { cast.answer!(cast.next_question, { tap: mountains }) }.to raise_error(Magic::InvalidAnswer)
        expect(mountains.first(2)).to all(be_untapped)
      end
    end
  end

  describe "a hybrid spell ({1}{B/U})" do
    let(:sneakling) { Card("Mischievous Sneakling", owner: p1) }

    before do
      p1.hand.add(sneakling)
      p1.add_mana(black: 1, blue: 1, red: 1)
    end

    it "pays the hybrid symbol with black and generic with the colour the agent names" do
      cast = cast_candidate(sneakling)
      run_one_action(Magic::Agents::ScriptedAgent.new(answers: [cast], payments: [{ black: 1, generic: { red: 1 } }]))

      expect(p1.mana_pool.select { |_color, amount| amount.positive? }).to eq(blue: 1)
    end

    it "pays the hybrid symbol with blue instead" do
      cast = cast_candidate(sneakling)
      run_one_action(Magic::Agents::ScriptedAgent.new(answers: [cast], payments: [{ blue: 1, generic: { black: 1 } }]))

      expect(p1.mana_pool.select { |_color, amount| amount.positive? }).to eq(red: 1)
    end

    it "lists the hybrid symbols on the question" do
      expect(cast_candidate(sneakling).next_question.hybrid_symbols).to eq([:black_or_blue])
    end
  end

  describe "paying life for {B} (K'rrik, Son of Yawgmoth)" do
    let(:whisper) { Card("Nights Whisper", owner: p1) }

    before do
      ResolvePermanent("Krrik Son Of Yawgmoth", owner: p1)
      p1.hand.add(whisper)
      p1.add_mana(black: 1, red: 1)
    end

    it "asks yes/no for the {B}, and pays 2 life for it on yes" do
      cast = cast_candidate(whisper)
      expect(cast.next_question).to be_a(Magic::Questions::YesNo)

      run_one_action(Magic::Agents::ScriptedAgent.new(answers: [cast, true]))

      expect(p1.life).to eq(18)
      expect(p1.mana_pool.values.sum).to eq(1)
    end

    it "pays the {B} with mana on no" do
      cast = cast_candidate(whisper)
      run_one_action(Magic::Agents::ScriptedAgent.new(answers: [cast, false]))

      expect(p1.life).to eq(20)
      expect(p1.mana_pool.values.sum).to eq(0)
    end
  end
end
